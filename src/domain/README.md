# `src/domain/`

**Layer:** Domain (innermost ring of clean architecture)

## Strict rule
This directory imports **NOTHING** from outside `src/domain/`.
Not React, not React Native, not Supabase, not Expo, not even other `src/` directories.

If a file in here imports anything from outside this folder, the architecture is broken.

## What lives here
- `types/` — TypeScript types and interfaces (shape-only, no logic)
- `interfaces/` — contracts that infrastructure must implement
- `modules.registry.ts` — the 24-module list
- `words.data.ts` — the 402 words
- `svg.data.ts` — the 82 illustrations
- `generators/` — pure functions that produce questions

## Why
- Lets us unit-test every generator without booting React or Supabase
- Lets us swap any infrastructure (Supabase → another DB, hosted Whisper → local) by changing one line in `infrastructure/container.ts`
- Lets a new developer read the entire business model without learning React Native first

Stage 3 will populate this directory.
