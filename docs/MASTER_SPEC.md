# OKUMA DEDEKTİFİ — MASTER SPEC

> **This is the single source of truth.**
> It supersedes `MASTER_PLAN__1_.md`, `MASTER_PLAN_v3.md`, `AI_AGENT_PROMPT.md`, and `FILE1_FOUNDATION.md`.
> Archive those four. From now on, only this document.
>
> **Version:** 1.0 — Stage 0 Final
> **Project:** Okuma Dedektifi (Reading Detective)
> **Owner:** Ali Sağlam · Villa Akademia · Bursa, Turkey
> **Stack confirmed:** Expo SDK 55 (React Native 0.83) · Supabase · TypeScript

---

## Conflict resolution log

The four prior documents disagreed in seven places. Each one is now resolved. If a future doc, comment, or AI suggestion contradicts the table below, **this table wins**.

| # | Topic | What we are doing | Why |
|---|---|---|---|
| 1 | Speech recognition | Hosted Whisper large-v3-turbo on HuggingFace ZeroGPU Space, proxied through a Supabase Edge Function | Per AI_AGENT_PROMPT (latest). Free tier, best accuracy, server holds the secret token. |
| 2 | Animation library | React Native Reanimated + react-native-svg. Lottie-ready interface, no Lottie files in MVP | No designer yet. Lottie can be swapped behind `CharacterView` later with zero call-site changes. |
| 3 | Subscription tiers | Three only: Free / Student / Expert | Drops the "Family" tier from MASTER_PLAN__1_. Schema CHECK already matches. |
| 4 | Multi-child profiles | One child per account in MVP | Multi-child shipped in Phase 2. Avoids `parent → child` complexity in Stage 1 schema. |
| 5 | Teacher invite codes | None in MVP. Admin role set via direct SQL UPDATE | Removes a whole table and a whole flow. Add later if abuse appears. |
| 6 | Mic feature offline | Online-only in MVP. Show "İnternet gerekli" when offline | Hosted Whisper requires network. On-device Whisper deferred to Phase 2 if needed. |
| 7 | Expo SDK | SDK 55 (React Native 0.83) | Current stable as of Feb 25, 2026. SDK 51 from FILE1 is two majors behind. |

**Going forward rule:** when something here conflicts with a code suggestion (mine, yours, or any AI's), this doc wins. If you change your mind, edit this doc *first*, then the code.

---

## 1 · Product summary

A Turkish mobile app for children 5–12 with dyslexia, autism, speech delays, or general reading difficulty. Built around **phonological awareness**, the science-validated core skill for reading. The app never says "therapy" — the child is a detective solving puzzles.

**Three users:**

- **Child:** plays exercise modules, earns XP, dresses a character, listens to words, says them out loud, completes homework.
- **Parent:** monitors progress, exports weekly PDF reports, links the child to a specialist.
- **Specialist (admin role):** manages multiple students, assigns homework, creates milestone tests, adds words/categories, generates clinical PDF reports.

**Content already designed:**
- 393 Turkish words across 22 categories
- 82 hand-drawn SVG illustrations (rest fall back to emoji)
- 24 exercise modules with embedded academic citations
- Word data lives in `src/domain/words.data.ts` as a TypeScript constant

---

## 2 · Stack — final

### Frontend

| Concern | Choice | Notes |
|---|---|---|
| Framework | Expo SDK 55 + React Native 0.83 | TypeScript only, no `.js` files |
| Navigation | Expo Router v6 (matches SDK 55) | File-based, typed routes enabled |
| Server state | TanStack Query v5 | |
| Client state | Zustand | No Redux |
| Animation | React Native Reanimated v4 | Lottie-ready interface |
| SVG | react-native-svg + SvgXml | |
| Audio playback | expo-audio (replaces expo-av in SDK 55+) | |
| Audio recording | expo-audio | |
| Local DB | expo-sqlite (offline queue) | |
| Local KV | react-native-mmkv | |
| Push | expo-notifications | |
| Haptics | expo-haptics | |
| Fonts | @expo-google-fonts/baloo-2 + nunito | |
| Icons | @expo/vector-icons (Ionicons) | |
| Validation | zod | |
| Subscriptions | react-native-purchases (RevenueCat) | |
| PDF | react-native-html-to-pdf | |
| Date | date-fns | No moment.js |

### Backend (Supabase only — no separate Node server)

- PostgreSQL with **Row Level Security on every table** (no exceptions)
- Supabase Auth (email/password + email verification)
- Supabase Storage (`audio/`, `images/`, `reports/`)
- Edge Functions (Deno + TypeScript)
- Supabase Realtime (homework completion → teacher)

### External services

- **TTS audio:** Google Cloud Text-to-Speech, voice `tr-TR-Wavenet-B`, called once per word at content creation, output stored in Storage. ~$0.
- **Speech recognition:** Whisper large-v3-turbo on HuggingFace ZeroGPU Space (free), accessed via `evaluate-pronunciation` Edge Function. Client never touches HuggingFace directly.
- **Subscriptions:** RevenueCat. Receipts validated server-side via `validate-subscription` Edge Function.
- **Push:** Expo Push Notification Service (free).

### Banned dependencies

`Redux`, `Firebase`, `Segment`/`Amplitude`/`Mixpanel`, `axios`, `moment`, `lodash`, class-based React components, the `any` type.

---

## 3 · Architecture (clean architecture + SOLID)

Four layers. Dependencies point inward only.

```
app/  +  src/presentation/          ← screens, components, hooks
        ↓ depends on ↓
src/application/                     ← use cases (one function = one action)
        ↓ depends on ↓
src/domain/                          ← types, interfaces, words, modules, generators
        ↑ implemented by ↑
src/infrastructure/                  ← Supabase, audio, RevenueCat, push
```

**Hard rule:** `src/domain/` imports nothing from outside `src/domain/`. CI lint-checks this.

**SOLID applied:**

- **S** — one file = one concern. If you need "and" to describe a function, split it.
- **O** — `MODULES_REGISTRY` is the only place modules are added. Session screen reads it; never modified to add a module.
- **L** — every infrastructure thing is behind an interface (`ISpeechRecognizer`, `IProgressRepository`, etc). Swap implementations by changing one line in `container.ts`.
- **I** — `IStudentProgressService` and `ITeacherService` are separate. Student components never see the teacher interface.
- **D** — high-level code depends on interfaces, not concrete classes. Wired together once in `src/infrastructure/container.ts`.

---

## 4 · File structure (final)

This replaces the file structure from all prior docs. Every file goes exactly here.

```
okuma-dedektifi/
├── app/                              # Expo Router — ALL screens
│   ├── _layout.tsx                   # Root: providers + auth gate
│   ├── (auth)/
│   │   ├── _layout.tsx
│   │   ├── login.tsx
│   │   ├── register.tsx
│   │   └── verify-email.tsx
│   ├── onboarding/
│   │   ├── welcome.tsx
│   │   └── create-profile.tsx
│   ├── (student)/                    # Student tab navigator
│   │   ├── _layout.tsx
│   │   ├── home.tsx
│   │   ├── learn.tsx
│   │   ├── practice.tsx
│   │   ├── progress.tsx
│   │   └── rewards.tsx
│   ├── (teacher)/                    # admin role only
│   │   ├── _layout.tsx
│   │   ├── dashboard.tsx
│   │   ├── students/
│   │   │   ├── index.tsx
│   │   │   └── [studentId].tsx
│   │   ├── assignments/
│   │   │   ├── index.tsx
│   │   │   └── create.tsx
│   │   ├── content/
│   │   │   ├── categories.tsx
│   │   │   └── words.tsx
│   │   ├── tests/
│   │   │   ├── index.tsx
│   │   │   └── create.tsx
│   │   └── reports/
│   │       └── [studentId].tsx
│   ├── session/
│   │   └── [moduleId].tsx
│   ├── result.tsx
│   ├── milestone-test.tsx
│   └── paywall.tsx
│
├── src/
│   ├── config/
│   │   ├── design-tokens.ts          # colors, spacing, radius, shadows
│   │   ├── typography.ts             # font scale
│   │   ├── animations.ts             # spring + timing configs
│   │   ├── character-triggers.ts     # CharacterTrigger union + map
│   │   ├── xp-rules.ts               # XP_RULES constant
│   │   ├── constants.ts              # all magic numbers
│   │   └── error-messages.ts         # Turkish user-facing errors
│   ├── domain/                       # NO imports from outside this dir
│   │   ├── types/
│   │   │   ├── word.types.ts
│   │   │   ├── module.types.ts
│   │   │   ├── session.types.ts
│   │   │   ├── character.types.ts
│   │   │   ├── user.types.ts
│   │   │   ├── assignment.types.ts
│   │   │   └── subscription.types.ts
│   │   ├── interfaces/
│   │   │   ├── speech-recognizer.interface.ts
│   │   │   ├── progress-repository.interface.ts
│   │   │   ├── character-repository.interface.ts
│   │   │   ├── assignment-repository.interface.ts
│   │   │   ├── teacher-repository.interface.ts
│   │   │   ├── notification-service.interface.ts
│   │   │   └── subscription-service.interface.ts
│   │   ├── modules.registry.ts       # the 24-module list
│   │   ├── words.data.ts             # 393 words
│   │   ├── svg.data.ts               # 82 SVGs
│   │   └── generators/               # 24 pure functions, one per module
│   │       ├── index.ts
│   │       ├── shuffle.ts
│   │       └── gen-*.ts              # 24 generators
│   ├── application/                  # use cases
│   │   ├── words/
│   │   ├── sessions/
│   │   ├── character/
│   │   ├── assignments/
│   │   └── reports/
│   ├── infrastructure/
│   │   ├── container.ts              # DI wiring — ONE place
│   │   ├── supabase/
│   │   │   ├── client.ts
│   │   │   └── *.repository.ts
│   │   ├── audio/
│   │   │   ├── whisper-proxy.service.ts
│   │   │   ├── recorder.service.ts
│   │   │   └── audio-player.service.ts
│   │   ├── storage/
│   │   │   ├── mmkv.ts
│   │   │   └── sqlite.ts
│   │   ├── revenuecat/
│   │   │   └── subscription.service.ts
│   │   └── notifications/
│   │       └── expo.service.ts
│   └── presentation/
│       ├── components/               # reusable UI, no business logic
│       ├── screens/                  # session screen variants
│       ├── hooks/                    # useSession, useAudio, etc.
│       └── animations/
│
├── supabase/
│   ├── migrations/
│   │   ├── 001_initial_schema.sql
│   │   ├── 002_character_system.sql
│   │   ├── 003_assignments.sql
│   │   └── 004_teacher_notes.sql
│   └── functions/
│       ├── generate-tts/
│       ├── evaluate-pronunciation/
│       ├── check-milestone/
│       ├── send-notification/
│       ├── validate-subscription/
│       └── generate-report/
│
├── assets/
│   ├── character/                    # SVG-based animated character
│   ├── fonts/
│   └── images/
│
├── docs/
│   └── MASTER_SPEC.md                # this file
├── .env.example
├── app.json
├── eas.json
├── tsconfig.json
└── package.json
```

---

## 5 · Design system (the only one)

The design prototype you sent will guide the visual look of screens. The design system below is the **token layer** — colors, typography, spacing — that every component reads from. Components never hardcode values. When you decide to evolve the visual style later, you change `src/config/design-tokens.ts` and `src/config/typography.ts` and the whole app updates.

### Colors

```ts
// src/config/design-tokens.ts
export const colors = {
  primary:        '#F5A623', primaryDark: '#D4861A',
  primaryLight:   '#FDE9C2', primaryXLight: '#FFF8ED',
  secondary:      '#1A7A6E', secondaryLight: '#C5EDE9',
  accent:         '#FF5F5F', accentLight: '#FFD4D4',
  success:        '#5AC94A', successLight: '#D4F5CE',
  warning:        '#FFBB30',
  error:          '#FF7575',  errorLight: '#FFDADA',  // soft coral, never clinical red
  bg:             '#FFF9F0',  surface: '#FFFFFF', surfaceWarm: '#FFFBF4',
  textPrimary:    '#2C1810',  textSecond: '#6B4D3A', textMuted: '#C4A882',
  level0: '#E8F7F5', level1: '#FEF3DC', level2: '#EDE4FF',
  level3: '#FFE8E8', level5: '#E8F5E8',
  xpGold: '#FFB800', xpGoldLight: '#FFF3B0',
  starFull: '#FFB800', starEmpty: '#DDD0BB',
} as const

export const spacing = { xs:4, sm:8, md:16, lg:24, xl:32, xxl:48 } as const
export const radius  = { xs:6, sm:12, md:20, lg:28, xl:40, card:24, full:9999 } as const

export const shadows = {
  soft:   { shadowColor:'#2C1810', shadowOffset:{width:0,height:3}, shadowOpacity:0.08, shadowRadius:12, elevation:3 },
  card:   { shadowColor:'#F5A623', shadowOffset:{width:0,height:6}, shadowOpacity:0.15, shadowRadius:20, elevation:6 },
  button: { shadowColor:'#1A7A6E', shadowOffset:{width:0,height:4}, shadowOpacity:0.25, shadowRadius:12, elevation:5 },
}
```

### Typography

```ts
// src/config/typography.ts
export const typeScale = {
  wordBig:  { fontSize:42, fontFamily:'Baloo2_800ExtraBold', letterSpacing:6 },
  wordMed:  { fontSize:28, fontFamily:'Baloo2_800ExtraBold', letterSpacing:4 },
  h1:       { fontSize:26, fontFamily:'Nunito_700Bold' },
  h2:       { fontSize:20, fontFamily:'Nunito_700Bold' },
  body:     { fontSize:16, fontFamily:'Nunito_600SemiBold', lineHeight:24 },
  small:    { fontSize:13, fontFamily:'Nunito_500Medium', lineHeight:18 },
  letter:   { fontSize:28, fontFamily:'SpaceMono_700Bold', letterSpacing:3 },
  // letterSpacing on word displays is a deliberate dyslexia-friendly choice
} as const
```

### Animation contract

Every component obeys these rules:

- Button press: scale → 0.95 (80ms), spring back (damping 15, stiffness 400)
- Correct: green border flash (120ms) + scale 1.0→1.06→1.0 + 5-star burst + XP float-up + character `happy` + `Haptics.notificationAsync(Success)`
- Wrong: error border flash (100ms) + horizontal shake (±8px × 3, 80ms each) + random encouraging text + character `wrong` + `Haptics.impactAsync(Light)`
- Session complete: stars fall from top, staggered 200ms each + character `wave`
- Level up: full-screen confetti + character `celebrate`

**Rule:** never use clinical red. Use `colors.error` (warm coral).

### Touch targets

All tappable elements ≥ 48×48pt. Answer buttons for children ≥ 80px height.

---

## 6 · Word + module system

### Word bank (393 words, 22 categories)

```ts
interface Word {
  kat:   string         // category, e.g. 'Hayvanlar'
  word:  string         // 'kalem'
  emoji: string         // fallback emoji
  syl:   string[]       // ['ka','lem']
  n:     number         // syllable count
  first: string         // first letter/sound
  last:  string         // last letter/sound
  rk:    string | null  // rhyme group
}
```

### Modules (24 total)

Five `screenType` values route to five session components:

| screenType | What it renders |
|---|---|
| `quiz` | Multiple-choice answer buttons |
| `builder` | Drag-and-drop tile ordering |
| `phoneme` | Keyboard text input |
| `memory` | Adaptive flash + recall |
| `visual` | 3×3 tap grid |
| `explore` | Word card carousel |

**Levels** in the registry: 0 (preparation), 1 (letter), 2 (syllable), 3 (phoneme), 5 (fluency/RAN).

The full registry with `science` and `familyTip` text per module ports verbatim from `FILE1_FOUNDATION.md` lines 2700–2997. Do not rewrite the academic text — it is from peer-reviewed research.

### Generator rules

Every file in `src/domain/generators/`:

- Pure function: `(words: Word[]) => Question[]`
- Imports nothing outside `src/domain/`
- Returns ≥ 5 questions
- Filters null/undefined with `.filter(Boolean)`
- Uses the `shuffle` utility from `src/domain/generators/shuffle.ts`
- Has a Jest unit test, no mocks

---

## 7 · Database schema (master version)

Four migrations, run in order. RLS on every table. Detailed SQL is in `STAGE_1_BACKEND.md` (delivered next stage).

```
001_initial_schema.sql
   profiles, teacher_students, categories, words,
   student_word_progress, session_logs
   + auth trigger that creates profile on signup
   + role escalation prevention policy

002_character_system.sql
   character_items, student_character, xp_transactions
   + auth trigger updated to also create student_character
   + xp_transactions append-only (INSERT via service role only)

003_assignments.sql
   test_templates, student_milestones, assignments, notifications
   + FK from session_logs to assignments

004_teacher_notes.sql
   teacher_notes (with note_type + include_report flag)
```

**Subscription tier values** (CHECK constraint on `profiles.subscription_status`):
`'free' | 'trial' | 'student' | 'expert'`. **No 'family' tier.**

**Role values** (CHECK constraint on `profiles.role`):
`'student' | 'admin'`. Set by DB trigger to `student` on signup. Admin set via direct SQL only — there is no client-callable path to write `admin`.

---

## 8 · Authentication flow

```
register form (full_name, email, password ≥ 8)
  → supabase.auth.signUp({ email, password, options: { data: { full_name } } })
  → DB trigger: INSERT profiles (role='student', subscription_status='trial')
                INSERT student_character (total_xp=0)
  → Supabase sends Turkish verification email
  → app navigates to /(auth)/verify-email (cannot proceed)
  → user taps link → deep link okuma-dedektifi://verify?token=X&type=email
  → supabase.auth.verifyOtp({ token, type: 'email' })
  → success → /onboarding/create-profile
```

Role-based routing in `app/_layout.tsx`:

```ts
if (!session)         router.replace('/(auth)/login')
else if (!verified)   router.replace('/(auth)/verify-email')
else if (role==='admin') router.replace('/(teacher)')
else                  router.replace('/(student)')
```

Deep links in `app.json`:
- `okuma-dedektifi://verify?token=X&type=email`
- `okuma-dedektifi://homework/[id]`
- `okuma-dedektifi://reset-password?token=X`

---

## 9 · Subscriptions — three tiers

| Tier | Price | What's in |
|---|---|---|
| Free (forever) | ₺0 | First 3 categories (Hayvanlar, Meyveler, Renkler) · Level 0 modules + Harf Avcısı · Base character + 3 starter items · 7 days history · 1 PDF/month |
| Trial | ₺0 / 7 days | Everything Student tier has, for 7 days |
| Student | ₺49/ay or ₺349/yıl | All 22 categories · all 24 modules · Learn + Revision modes · milestone tests · TTS for all words · mic pronunciation · full character system · unlimited history · unlimited student PDFs |
| Expert | ₺149/ay or ₺999/yıl | Student + teacher dashboard, homework system, test templates, teacher PDFs, push notifications, word/category management |

Yearly always shown as **"2 ay bedava!"** when both options are visible.

**Receipt validation** is server-side only. `validate-subscription` Edge Function calls RevenueCat API, updates `profiles.subscription_status` and `profiles.subscription_expires`. Client reads from DB; never trusts itself.

---

## 10 · Speech recognition flow (final)

```
Child taps mic
  → expo-audio records to local file
  → useMicrophone hook calls container.speechRecognizer.evaluate(uri, expectedWord)
  → WhisperProxyService POSTs audio to Supabase Edge Function evaluate-pronunciation
  → Edge Function (with WHISPER_SECRET_TOKEN env) POSTs to HuggingFace ZeroGPU Space
  → Space runs Whisper large-v3-turbo, returns transcript
  → Edge Function returns { transcript, similarity } to client
  → Hook compares similarity against PRONUNCIATION_THRESHOLD (0.80)
  → UI shows correct / close / wrong feedback
```

Three thresholds:
- `similarity > 0.80` → correct, +20 XP, character `happy`
- `0.50 < similarity ≤ 0.80` → close, "Neredeyse! 🌟", retry, no XP
- `similarity ≤ 0.50` → wrong, encouraging text, retry, max 3 attempts then show correct answer

**Never display a numeric score to the child.** Just pass / try again. Children with speech delays do not need a percentage staring at them.

---

## 11 · Character system

**MVP implementation:** React Native Reanimated + react-native-svg layered components. **Lottie-ready interface:** when you get a designer, swap the internals of `CharacterView` for `LottieView`; nothing that *uses* `CharacterView` changes.

```ts
type CharacterTrigger =
  | 'idle' | 'happy' | 'celebrate' | 'wrong' | 'wave' | 'run' | 'sleep'

interface CharacterViewProps {
  trigger: CharacterTrigger
  size?: 'small' | 'medium' | 'large'   // 80 | 160 | 240 px
  equippedItems?: EquippedItems
  onAnimationFinish?: () => void
  loop?: boolean
}
```

XP economy in `src/config/xp-rules.ts`:

```ts
export const XP_RULES = {
  wordCorrect: 10, wordCorrectPronounce: 20,
  sessionComplete: 30, sessionPerfect: 50,
  assignmentComplete: 75, assignmentPerfect: 100,
  milestoneTest: 80, milestoneTestPerfect: 150,
  dailyLogin: 15, streak3Days: 30, streak7Days: 100, streak30Days: 300,
} as const
```

XP awards happen **server-side** via the `xp_transactions` append-only ledger. Clients can read but not insert XP rows directly. The mutation goes through an RPC or Edge Function (decided in Stage 6).

17 seed items across 5 slots (hat / shirt / shoes / acc / bg) with three rarities (common / rare / legendary), unlocked at XP thresholds 0 / 150–300 / 600–1500.

---

## 12 · Stage roadmap (gates)

You complete one stage 100% before starting the next. "Done when" is the gate.

| # | Stage | Done when |
|---|---|---|
| 0 | **This doc + design tokens + corrected `package.json`** | You sign off and we lock the spec |
| 1 | Backend (Supabase) | All 4 migrations run, RLS verified, 22 categories + 402 words + 17 items seeded, 3 Edge Functions scaffolded, one TTS audio file generated end-to-end |
| 2 | App scaffold + auth | Real account registers, verifies via email, role-routes to right tab nav |
| 3 | Domain layer | All 402 words + 82 SVGs + 24 generators + registry ported. Jest passes. Every generator returns ≥5 valid questions. |
| 4 | Student core (no audio) | Full session for each of 6 screen types completes and persists to Supabase |
| 5 | Audio (TTS + mic) | Tap-to-hear works on every word; mic gives correct feedback ≥80% on clear pronunciations |
| 6 | Character + XP | Completing exercises adds XP, threshold crossed, item unlocks visibly on character |
| 7 | Teacher panel | Admin assigns homework → appears on student home → completion notifies teacher |
| 8 | PDF + milestones + push | Both PDFs generate; 50-word milestone fires test; push notifications arrive |
| 9 | Subscriptions + paywall | Trial expires, paywall blocks premium content, purchase unlocks it |
| 10 | Offline + polish + store prep | Airplane-mode session syncs on reconnect; both store builds upload |
| 11 | Beta + launch | Real children testing; fixes; store submission; review cycle |

---

## 13 · Coding standards (enforce on every commit)

- TypeScript only. Zero `.js` files. Zero `any`.
- Every exported function has a return type and a JSDoc comment.
- No magic numbers — all constants live in `src/config/constants.ts`.
- Functional components only. Hooks at top, derived state next, handlers next, return last.
- `StyleSheet.create()` for all styles. No inline style objects in JSX (other than computed dynamic values).
- Layer rules:
  - `src/domain/` imports nothing outside itself
  - `src/application/` imports only from `src/domain/`
  - `src/infrastructure/` imports from `src/domain/` and external packages
  - `src/presentation/` imports from `src/application/`, `src/domain/`, and `src/infrastructure/container.ts` only
- Errors: every async op has try/catch. Users see only friendly Turkish messages from `src/config/error-messages.ts`. Raw errors are `console.error`'d in dev, suppressed in prod.

---

## 14 · What to do at the end of Stage 0

You receive three deliverables: this doc, a working `package.json`, and design-tokens files. To finish Stage 0:

- [ ] Read this doc end to end
- [ ] Confirm or change the conflict-resolution table (Section "Conflict resolution log")
- [ ] Confirm or change the subscription pricing
- [ ] Confirm or change the deferred items (multi-child, on-device Whisper, teacher invite codes, Family tier)
- [ ] Tell me to proceed to Stage 1

When all five boxes are checked, I generate the Stage 1 zip: complete migration SQL, seed scripts, Edge Function scaffolds, and Supabase setup checklist.

---

*Master spec v1.0 — Stage 0 Final*
*Okuma Dedektifi · Villa Akademia · 2026*
