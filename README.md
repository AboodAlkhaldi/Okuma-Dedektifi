# Okuma Dedektifi

Turkish phonological-awareness mobile app for children 5–12.
Built with Expo SDK 55 + Supabase.

> **Two files you read before doing anything:**
> 1. [`docs/MASTER_SPEC.md`](docs/MASTER_SPEC.md) — the single source of truth
> 2. [`BUILD_INSTRUCTIONS.md`](BUILD_INSTRUCTIONS.md) — the operating procedure for any AI coding agent (Claude Code, Cursor, etc.)
>
> If something here disagrees with `MASTER_SPEC.md`, the spec wins.

## Project status

**Stage 0: Foundation locked** ✅

- Expo SDK 55, React Native 0.83
- Supabase backend (no separate Node server)
- Three subscription tiers: Free / Student / Expert
- Hosted Whisper for speech recognition
- React Native Reanimated + SVG character (Lottie-ready interface)
- Single-child-per-account in MVP

Next stage: Backend (Supabase migrations + Edge Functions).

## Quickstart (when Stage 1 is delivered)

This repo ships in two zips that you unpack into the **same directory**:

```bash
mkdir okuma-dedektifi && cd okuma-dedektifi
unzip ../okuma-stage-0.zip      # this zip — config + spec + design tokens
unzip ../okuma-content.zip      # the content zip — words, generators, types

# 1. Install dependencies
npm install

# 2. Copy env template and fill in your Supabase keys (after Stage 1)
cp .env.example .env

# 3. Health check
npm run doctor

# 4. Type-check (expect 2 known errors — see src/domain/KNOWN_ISSUES.md)
npm run type-check
```

You will not be able to start the app until Stage 1 backend is set up. Stages 0 + content ship the spec, project skeleton, and domain content.

## Repo layout

See [`docs/MASTER_SPEC.md`](docs/MASTER_SPEC.md) → "File structure".

## Stages

| # | Name | Status |
|---|---|---|
| 0 | Foundation (this) | ✅ |
| 1 | Backend (Supabase) | next |
| 2 | App scaffold + auth | |
| 3 | Domain layer | |
| 4 | Student core | |
| 5 | Audio (TTS + mic) | |
| 6 | Character + XP | |
| 7 | Teacher panel | |
| 8 | PDF + milestones + push | |
| 9 | Subscriptions + paywall | |
| 10 | Offline + polish + store | |
| 11 | Beta + launch | |

Each stage has a "done when" gate in the master spec. We do not start the next stage until the current one passes its gate.

## License

Proprietary · Villa Akademia · 2026
