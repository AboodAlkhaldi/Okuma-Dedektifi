/**
 * Animation configs. Centralized so the entire app feels consistent.
 *
 * Used with react-native-reanimated v4: withSpring(value, springConfigs.press)
 * Every animation has a purpose. Nothing animates just to animate.
 */

import { Easing } from 'react-native-reanimated'

export const springConfigs = {
  // Button press — fast and snappy
  press:     { damping: 15, stiffness: 400 },

  // Card entrance — bouncy and playful
  cardEnter: { damping: 10, stiffness: 200 },

  // Character bounce — elastic and fun
  character: { damping: 6,  stiffness: 180 },

  // XP number floating up — smooth exit
  xpFloat:   { damping: 20, stiffness: 300 },
} as const

export const timingConfigs = {
  feedback: { duration: 120, easing: Easing.out(Easing.quad) },
  screen:   { duration: 280, easing: Easing.inOut(Easing.quad) },
  shake:    { duration: 80,  easing: Easing.linear },
} as const

/**
 * Encouraging messages shown on wrong answer.
 * Pick one at random each time. Never the same one twice in a row.
 */
export const ENCOURAGEMENTS = [
  'Tekrar dene! 💪',
  'Neredeyse! 🌟',
  'Denemeye devam! ⭐',
  'Hemen öğreneceksin! 🎯',
  'Az kaldı! ✨',
  'Sen yapabilirsin! 🦁',
] as const

export type Encouragement = typeof ENCOURAGEMENTS[number]
