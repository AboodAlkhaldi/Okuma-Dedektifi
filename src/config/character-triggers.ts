export type CharacterTrigger =
  | 'idle'
  | 'happy'
  | 'celebrate'
  | 'wrong'
  | 'wave'
  | 'run'
  | 'sleep'

// Maps trigger → looping behavior
export const CHARACTER_LOOPS: Record<CharacterTrigger, boolean> = {
  idle:      true,
  happy:     false,
  celebrate: false,
  wrong:     false,
  wave:      false,
  run:       true,
  sleep:     true,
}

// Maps app event → character trigger
export const EVENT_TRIGGER_MAP = {
  appOpen:         'happy',
  answerCorrect:   'happy',
  answerWrong:     'wrong',
  sessionComplete: 'wave',
  levelUp:         'celebrate',
  itemUnlocked:    'celebrate',
  homeScreenIdle:  'idle',
  idleTimeout:     'sleep',
  loading:         'run',
} as const satisfies Record<string, CharacterTrigger>
