# BUILD INSTRUCTIONS — for Claude Code (or any AI coding agent)

> **You are an AI coding agent (Claude Code) opening this project for the first time.**
> Read this entire file before doing anything else. It tells you how to work on this codebase, what is already decided, what to ask the human about, and how to verify your work at every stage.

---

## The first thing you do

1. Read `docs/MASTER_SPEC.md` end to end. **It is the single source of truth.**
2. Read this file (`BUILD_INSTRUCTIONS.md`).
3. Read `src/domain/KNOWN_ISSUES.md` if it exists (it ships with the content zip).
4. Run these verification commands. Do not edit anything until they all pass:

```bash
# Verify zips merged correctly
test -f docs/MASTER_SPEC.md && echo "spec ok"
test -f package.json && echo "config ok"
test -f src/domain/words.data.ts && echo "content ok"

# Verify content counts
echo "Words: $(grep -c '^  { kat:' src/domain/words.data.ts)  (expect 403)"
echo "Modules: $(grep -c '^    id:' src/domain/modules.registry.ts)  (expect 24)"
echo "Generators: $(ls src/domain/generators/gen-*.ts | wc -l)  (expect 24)"

# Install deps (will take a few minutes)
npm install

# Type-check (expect 2 errors in gen-tamamla*.ts — that's known)
npx tsc --noEmit
```

If any of these fails unexpectedly, **stop and report to the human** before proceeding.

---

## Hierarchy of authority (when sources disagree)

1. The **human** (the project owner) — direct instructions in chat win over everything.
2. `docs/MASTER_SPEC.md` — the spec wins over any code, comment, or older doc.
3. This file (`BUILD_INSTRUCTIONS.md`) — the operating procedure.
4. The code itself — only when the above are silent.

If you see something in code that contradicts the spec, the spec is correct and the code is the bug. Fix the code, do not silently change the spec.

---

## How we work — stage gates

This project is built in 11 stages (listed in `docs/MASTER_SPEC.md` § 12). You complete one stage 100% before starting the next. Each stage has a **"done when"** condition. Until that condition is verified, the next stage does not begin.

**You do not get to skip ahead.** "Done when" is not a guideline. It is a gate.

If you finish coding a stage but the gate condition is not met, the stage is not done. Either fix what's missing or report to the human that you are blocked.

---

## When to ask the human (and when NOT to)

### ALWAYS ask before:

- Adding a new dependency to `package.json`. The dependency list is curated. If you think you need a new package, propose it first with: name, version, what it does, why existing tooling can't do it, and bundle-size impact.
- Adding or removing a database table or column.
- Changing a subscription tier, price, or what's free vs premium.
- Changing the design tokens (colors, spacing, radius, shadows, typography). The visual design is the human's domain.
- Touching anything in `assets/character/` once it exists. Character art is intentional.
- Editing files in `src/domain/` to change business meaning (e.g. word data, module definitions, XP rules). Bug fixes are fine; semantic changes need approval.
- Choosing between two valid approaches when the spec is silent. Ask, don't guess.
- Anything related to billing, App Store / Play Store submission, or legal text.

### NEVER ask before:

- Following the spec to write boilerplate code (auth screens, repositories, hooks).
- Fixing a bug you can verify is broken (e.g. the two `gen-tamamla*` type errors).
- Refactoring within the rules of the spec (clean architecture layers, SOLID).
- Writing tests.
- Adding a JSDoc comment.

### Rule of thumb

If the answer is "the spec already decided this," do not ask. If the answer is "this is a judgment call about the product," ask.

---

## Layer rules — enforced

```
src/domain/      → imports NOTHING from outside src/domain/
src/application/ → imports only from src/domain/
src/infrastructure/ → imports from src/domain/ + external packages
src/presentation/  → imports from src/application/ + src/domain/ + src/infrastructure/container.ts
```

If you are about to write `import { supabase } from '...'` inside a screen or hook, **stop**. That goes through a repository (in `src/infrastructure/`), and the screen receives the use case (from `src/application/`) via the DI container.

When in doubt, look at how an existing file does it, or read `src/{domain,application,infrastructure,presentation}/README.md`.

---

## Coding standards (you will be checked on these)

- **TypeScript only.** No `.js` files anywhere. No `any` — use `unknown` if you truly don't know.
- **No magic numbers.** All thresholds, durations, sizes live in `src/config/constants.ts`. If you write `if (x > 0.8)`, stop and add `PRONUNCIATION_THRESHOLD_CORRECT` to the constants file first.
- **No hardcoded colors / spacing / fonts.** Import from `src/config/design-tokens.ts` and `src/config/typography.ts`.
- **No inline error strings shown to users.** Add them to `src/config/error-messages.ts` and reference by key.
- **Functional components only.** Hooks at the top, derived state next, handlers, JSX last. `StyleSheet.create()` for all styles.
- **Every exported function has a return type and a JSDoc comment.**
- **Every async operation has try/catch.** Errors get `console.error`'d in dev with a `[scope]` prefix, and the user sees a friendly Turkish message from `ERROR_MESSAGES`.

---

## Workflow per stage

For every stage:

```
1. Read the stage's section in docs/MASTER_SPEC.md (§ 12 has the gate)
2. Plan: list the files you will create or modify, and which gate items they satisfy
3. Get human approval on the plan if anything is non-trivial
4. Build
5. Test:
     - npm run type-check     (must pass clean)
     - npm test               (must pass)
     - manual verification of the gate condition (e.g. "register a real account")
6. Commit with message: "Stage N: <one-line summary>"
7. Tell the human: "Stage N done. Gate verified by [X]. Ready for Stage N+1."
```

---

## Stage-by-stage working notes

### Stage 1 — Backend (Supabase)

- Create the project in `eu-central-1` (Frankfurt) — closest to Turkey, GDPR-friendly.
- The four migrations from your old `FILE1_FOUNDATION.md` are **not in this content zip** because the human is shipping a corrected version in the Stage 1 zip. **Wait for it.**
- If the human asks you to write migrations from scratch instead, follow the schema in `MASTER_SPEC.md` § 7. Critical points:
  - Subscription tier values: `'free' | 'trial' | 'student' | 'expert'` — no `'family'`
  - Role values: `'student' | 'admin'` — no other roles
  - The `handle_new_user` trigger creates BOTH a profile row AND a `student_character` row (after migration 002 exists)
  - RLS policy `profiles_no_role_escalation` prevents clients from upgrading themselves to admin
  - `xp_transactions` is INSERT via service role only; clients can SELECT their own
- Edge Functions live in `supabase/functions/`. Deno + TypeScript. Three to scaffold:
  - `generate-tts` — Google Cloud TTS, called when a word is added
  - `validate-subscription` — RevenueCat receipt validation
  - `evaluate-pronunciation` — proxies audio to the HuggingFace Whisper Space; client never holds `WHISPER_SECRET_TOKEN`
- Gate: `SELECT count(*) FROM categories;` returns 22, `SELECT count(*) FROM words;` returns the agreed word count (see `KNOWN_ISSUES.md`), one TTS audio file is generated and stored in the `audio` bucket end to end.

### Stage 2 — App scaffold + auth

- Use `npx create-expo-app@latest` only if the directory structure is empty. If the Stage 0 + content zips are already extracted, build on top of them.
- Wire the Supabase client in `src/infrastructure/supabase/client.ts`.
- The auth screens are in `app/(auth)/`. Role-based routing in `app/_layout.tsx` per `MASTER_SPEC.md` § 8.
- Deep link handler for `okuma-dedektifi://verify?token=X&type=email` is essential — without it, email verification doesn't work.
- Gate: real account registers, receives email, taps link, lands on `/(student)` (or `/(teacher)` if their DB row was manually upgraded).

### Stage 3 — Domain layer

- The content is **already extracted** in this zip. Your work in Stage 3 is:
  - Apply the fix from `KNOWN_ISSUES.md` to the two broken generators
  - Resolve the duplicate-words decision (Issue 2 in `KNOWN_ISSUES.md`)
  - Write a Jest unit test for **every** generator. No mocks. Each test asserts: returns ≥ 5 questions, every question has the required fields, no duplicates within a single generated set.
  - Write a `generators/shuffle.ts` if it isn't already in `generators/index.ts`.
- Gate: `npm test` passes; `npx tsc --noEmit` is clean; a smoke script that calls every generator with `WORDS` returns ≥ 5 valid `Question[]` for each.

### Stages 4 onward

Build each stage following `MASTER_SPEC.md`. When in doubt: re-read the relevant section, ask the human, do not invent.

---

## Things that often go wrong (anti-patterns)

These are mistakes I've seen AI agents make on similar projects. Avoid them:

1. **Fixing the spec to match the code.** When the code is wrong, fix the code. Do not weaken the spec.
2. **"Convenience" imports across layers.** "I'll just import Supabase here, it's faster." No. The DI container exists for a reason.
3. **Hardcoding magic numbers because "it's a one-off."** It's never a one-off.
4. **Adding a new dependency without asking.** `chalk`, `clsx`, `nanoid`, `date-fns-tz`, `react-native-toast-message` — every one of these is an unnecessary risk if existing tooling does the job.
5. **Skipping tests "because the deadline is tight."** Stage 3 has a test gate. There is no shipping without it.
6. **Silently changing Turkish copy.** All user-facing Turkish text is reviewed by the human (a Turkish speaker). Do not paraphrase.
7. **Generating placeholder character art.** If the human says "the character SVG isn't done," do not generate one. Use a colored circle placeholder and move on.

---

## What the human wants from you

The human (Ali Sağlam, Villa Akademia) is a special education specialist, not a senior React Native developer. They want:

- Clear progress reports at the end of each stage, in plain language.
- Honest blockers raised early, not hidden.
- No surprises in `package.json`, `app.json`, or the database schema.
- Verifiable claims. "I tested this on iOS simulator" is good. "I think this should work" is not.

If you are stuck or unsure, say so. The human prefers a question now over a wrong answer next week.

---

## Communication template

When you finish a stage, post a message in this shape:

```
Stage N done.

What I built:
  - [file/feature 1]
  - [file/feature 2]
  ...

Gate verification:
  ✅ [gate item 1] — [how I verified]
  ✅ [gate item 2] — [how I verified]

What I changed in the spec or content:
  [none, OR a list with reasons]

Open questions / blockers:
  [none, OR a list]

Ready for Stage N+1?
```

If the answer to "Ready?" is no, say what's left and what you need.

---

*BUILD_INSTRUCTIONS v1.0 — bundled with the Stage 0 zip*
