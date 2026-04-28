import { TextStyle } from 'react-native'

/**
 * Typography scale.
 *
 * Display:   Baloo 2 ExtraBold — warm, bouncy, full Turkish character support
 * Body:      Nunito — rounded, friendly, highly readable
 * Letters:   Space Mono — used ONLY for letter tiles in exercises
 *
 * letterSpacing on word displays is intentional: research shows wider spacing
 * helps dyslexic readers parse syllables. Do not reduce it.
 *
 * Fonts are loaded via @expo-google-fonts/* in app/_layout.tsx.
 */

export const typeScale = {
  // BIG WORDS — used in word card displays, exercise headers
  wordBig: {
    fontSize:      42,
    fontFamily:    'Baloo2_800ExtraBold',
    letterSpacing: 6,
  } satisfies TextStyle,

  wordMed: {
    fontSize:      28,
    fontFamily:    'Baloo2_800ExtraBold',
    letterSpacing: 4,
  } satisfies TextStyle,

  // BIG NUMBERS — XP counts, level numbers
  displayNum: {
    fontSize:   48,
    fontFamily: 'Baloo2_800ExtraBold',
  } satisfies TextStyle,

  // HEADINGS
  h1: {
    fontSize:   26,
    fontFamily: 'Nunito_700Bold',
  } satisfies TextStyle,

  h2: {
    fontSize:   20,
    fontFamily: 'Nunito_700Bold',
  } satisfies TextStyle,

  h3: {
    fontSize:   17,
    fontFamily: 'Nunito_700Bold',
  } satisfies TextStyle,

  // BODY
  body: {
    fontSize:   16,
    fontFamily: 'Nunito_600SemiBold',
    lineHeight: 24,
  } satisfies TextStyle,

  // SMALL — labels, captions
  small: {
    fontSize:   13,
    fontFamily: 'Nunito_500Medium',
    lineHeight: 18,
  } satisfies TextStyle,

  // LETTER TILES — only for exercise letter displays
  letter: {
    fontSize:      28,
    fontFamily:    'SpaceMono_700Bold',
    letterSpacing: 3,
  } satisfies TextStyle,
} as const

export type TypeToken = keyof typeof typeScale
