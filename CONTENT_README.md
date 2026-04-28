# okuma-content — extracted domain data

This zip contains the **bulky, lossless-extracted content** from your `FILE1_FOUNDATION.md`:

- 22 categories of Turkish words (403 entries, 394 unique — see `KNOWN_ISSUES.md`)
- 24 module definitions with embedded academic citations (`science` field) and parent tips (`familyTip`)
- 24 generator functions (one per module — pure functions over `Word[]`)
- All TypeScript types and interfaces for the domain layer
- 82 placeholder SVG illustrations

## Why this is a separate zip

It's static content. Once extracted, it doesn't change much. Keeping it separate means:

- The Stage 0 zip stays small and focused on configuration
- This zip can be dropped into `src/` once and rarely touched again
- If you regenerate or refactor app code, this content is untouched

## How to use

After unzipping the **stage-0 zip** into your project, unzip this **content zip** into the **same root**:

```bash
unzip okuma-stage-0.zip -d okuma-dedektifi/
unzip okuma-content.zip -d okuma-dedektifi/
cd okuma-dedektifi
```

Both zips overlap in `src/` — they merge cleanly because no two files write to the same path.

## What you get

```
src/
├── config/
│   └── character-triggers.ts          # CharacterTrigger union + animation map
└── domain/
    ├── types/                          # 6 type files (Word, Module, Session, etc.)
    ├── interfaces/                     # 7 interfaces for infrastructure
    ├── generators/                     # 24 module generators + index + shuffle
    ├── words.data.ts                   # 403 word entries (~46 KB)
    ├── svg.data.ts                     # 82 placeholder SVGs
    └── modules.registry.ts             # the 24-module list
```

## Verification

After unzipping, you can verify nothing was corrupted:

```bash
# Word count (should print 403)
grep -c "^  { kat:" src/domain/words.data.ts

# Module count (should print 24)
grep -c "^    id:" src/domain/modules.registry.ts

# Generator count (should print 24)
ls src/domain/generators/gen-*.ts | wc -l

# Type-check
npx tsc --noEmit
```

The `npx tsc --noEmit` will report **2 known type errors** in `gen-tamamla.ts` and `gen-tamamla-bastan.ts`. These are real bugs from your existing code. Read `KNOWN_ISSUES.md` for the fix — apply it before Stage 3 sign-off.

## What is NOT in this zip

- `package.json`, `tsconfig.json`, `app.json`, `eas.json`, `.env.example` — those are in the **Stage 0 zip** (already corrected for SDK 55)
- Design tokens (`colors`, `spacing`, `radius`, `shadows`) — also Stage 0
- Constants (magic numbers) — also Stage 0
- Error messages — also Stage 0
- Database migrations — coming in **Stage 1 zip** (corrected for the schema decisions in `MASTER_SPEC.md`)
- Edge Functions, repositories, screens, hooks — Claude Code builds those locally, stage by stage

This is **content drop only**. Configuration and code generation happen separately.
