# `src/presentation/`

**Layer:** Presentation (UI building blocks, no routing)

## Rule
Imports from `src/application/` (use cases), `src/domain/` (types),
and `src/infrastructure/container.ts` only.

Components NEVER import a Supabase repository directly. They receive
their dependency through context that's wired up in `app/_layout.tsx`.

## What lives here
- `components/` — small, reusable UI: `WordCard`, `AnswerButton`, `XpBadge`, `CharacterView`, etc.
- `screens/` — screen-level UI components (the visual shell of a session screen). Routing
  files in `/app` import from here.
- `hooks/` — `useSession`, `useAudio`, `useCharacter`, `useSubscription`, etc.
- `animations/` — animation helper functions (correct burst, wrong shake, xp float)

## Routing belongs in `/app`, not here.
The `/app` directory is owned by Expo Router. Each screen file in `/app/*` is thin —
it imports a component from `src/presentation/screens/` and wires it to navigation.

Populated starting Stage 2.
