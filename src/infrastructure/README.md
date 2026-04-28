# `src/infrastructure/`

**Layer:** Infrastructure (adapters to the outside world)

## Rule
Imports from `src/domain/` (interfaces) and external packages.
Implements the interfaces defined in `src/domain/interfaces/`.

## What lives here
- `container.ts` — the **single** place where interfaces are wired to implementations.
  Tests can swap any implementation by changing one line.
- `supabase/` — Supabase repositories, all implementing domain interfaces
- `audio/` — TTS player, recorder, Whisper proxy
- `storage/` — MMKV (KV) and SQLite (offline queue)
- `revenuecat/` — subscription service
- `notifications/` — Expo push service

## Pattern: every service implements an interface

```ts
// src/domain/interfaces/speech-recognizer.interface.ts
export interface ISpeechRecognizer {
  evaluate(uri: string, expected: string): Promise<EvalResult>
}

// src/infrastructure/audio/whisper-proxy.service.ts
export class WhisperProxyService implements ISpeechRecognizer { ... }

// src/infrastructure/container.ts
export const container = {
  speechRecognizer: new WhisperProxyService(),
  // To swap to local Whisper later: change ONE line here.
}
```

Populated starting Stage 2.
