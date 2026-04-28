/**
 * Design tokens. The visual language of the app.
 * Components NEVER hardcode colors, spacing, or radius — they import from here.
 *
 * To evolve the look later: change values here, the whole app updates.
 */

export const colors = {
  // PRIMARY — warm saffron amber (the color of learning, curiosity, sunshine)
  primary:        '#F5A623',
  primaryDark:    '#D4861A',
  primaryLight:   '#FDE9C2',
  primaryXLight:  '#FFF8ED',

  // SECONDARY — deep teal (grounding, trustworthy, calm)
  secondary:      '#1A7A6E',
  secondaryLight: '#C5EDE9',

  // ACCENT — coral (celebration, energy, never danger)
  accent:         '#FF5F5F',
  accentLight:    '#FFD4D4',

  // SUCCESS / WARNING / ERROR — soft and warm. Never clinical red.
  success:        '#5AC94A',
  successLight:   '#D4F5CE',
  warning:        '#FFBB30',
  error:          '#FF7575', // soft warm coral
  errorLight:     '#FFDADA',

  // BACKGROUNDS — warm off-white, never harsh white
  bg:             '#FFF9F0',
  surface:        '#FFFFFF',
  surfaceWarm:    '#FFFBF4',

  // TEXT — warm browns, never pure black
  textPrimary:    '#2C1810',
  textSecond:     '#6B4D3A',
  textMuted:      '#C4A882',

  // LEVEL accents (module card tints)
  level0:         '#E8F7F5',
  level1:         '#FEF3DC',
  level2:         '#EDE4FF',
  level3:         '#FFE8E8',
  level5:         '#E8F5E8',

  // XP & rewards
  xpGold:         '#FFB800',
  xpGoldLight:    '#FFF3B0',
  starFull:       '#FFB800',
  starEmpty:      '#DDD0BB',
} as const

export type ColorToken = keyof typeof colors

export const spacing = {
  xs:  4,
  sm:  8,
  md:  16,
  lg:  24,
  xl:  32,
  xxl: 48,
} as const

export const radius = {
  xs:   6,
  sm:   12,
  md:   20,
  lg:   28,
  xl:   40,
  card: 24,
  full: 9999,
} as const

export const shadows = {
  // Soft shadow for cards
  soft: {
    shadowColor:   '#2C1810',
    shadowOffset:  { width: 0, height: 3 },
    shadowOpacity: 0.08,
    shadowRadius:  12,
    elevation:     3,
  },
  // Active question card — primary-tinted shadow
  card: {
    shadowColor:   '#F5A623',
    shadowOffset:  { width: 0, height: 6 },
    shadowOpacity: 0.15,
    shadowRadius:  20,
    elevation:     6,
  },
  // Primary action buttons — secondary-tinted shadow
  button: {
    shadowColor:   '#1A7A6E',
    shadowOffset:  { width: 0, height: 4 },
    shadowOpacity: 0.25,
    shadowRadius:  12,
    elevation:     5,
  },
} as const
