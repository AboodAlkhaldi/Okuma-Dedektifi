/**
 * All magic numbers live here. Components and use cases never inline numeric thresholds.
 * If you find yourself typing a literal number anywhere else, add it here first.
 */

// SPEECH RECOGNITION
export const PRONUNCIATION_THRESHOLD_CORRECT = 0.80   // ≥ 0.80 = correct
export const PRONUNCIATION_THRESHOLD_CLOSE   = 0.50   // 0.50–0.80 = "neredeyse"
export const MAX_MIC_ATTEMPTS                = 3      // before showing correct answer
export const MIC_RECORDING_MAX_MS            = 5000   // auto-stop at 5s

// MILESTONES
export const MILESTONE_DEFAULT_THRESHOLD     = 50     // words before first test
export const TEST_TEMPLATE_MIN_WORDS         = 10
export const TEST_TEMPLATE_RECOMMENDED_WORDS = 15
export const TEST_TEMPLATE_MAX_WORDS         = 20

// SESSIONS
export const SESSION_QUESTION_COUNT          = 20     // questions per session
export const SESSION_LEARN_MODE_MIN_REVISION = 5      // min learned words to use Revision
export const MEMORY_MODULE_TOTAL_ROUNDS      = 30
export const MEMORY_MODULE_START_LEVEL       = 3
export const MEMORY_MODULE_MAX_LEVEL         = 7

// CHARACTER
export const IDLE_SLEEP_TIMEOUT_MS           = 30_000 // before character "sleeps"
export const CHARACTER_SIZE_SMALL            = 80
export const CHARACTER_SIZE_MEDIUM           = 160
export const CHARACTER_SIZE_LARGE            = 240

// OFFLINE / SYNC
export const MAX_OFFLINE_QUEUE               = 100    // SQLite sessions before forced sync
export const SUBSCRIPTION_CACHE_MS           = 86_400_000 // 24 hours

// TIMING (RAN module response speed)
export const RAN_FAST_MS                     = 1500   // < 1500ms = success color
export const RAN_MODERATE_MS                 = 3000   // 1500–3000 = warning color

// UI
export const TOUCH_TARGET_MIN                = 48     // pt
export const ANSWER_BUTTON_MIN_HEIGHT        = 80     // pt, for kids 5–8

// AUTH
export const PASSWORD_MIN_LENGTH             = 8
