/**
 * User-facing Turkish error messages. Never show raw errors.
 *
 * Usage:
 *   try { ... } catch (e) {
 *     console.error('[saveSession]', e)
 *     showToast(ERROR_MESSAGES.generic)
 *   }
 */

export const ERROR_MESSAGES = {
  // NETWORK
  networkError:           'İnternet bağlantısı yok. Lütfen bağlantını kontrol et.',
  networkSlow:            'Bağlantı yavaş. Biraz bekle...',

  // AUTH
  authInvalid:            'E-posta veya şifre hatalı.',
  authEmailNotVerified:   'Önce e-postanı doğrulaman gerekiyor.',
  authEmailTaken:         'Bu e-posta zaten kayıtlı.',
  authWeakPassword:       'Şifre en az 8 karakter olmalı.',
  authResetSent:          'Şifre sıfırlama bağlantısı gönderildi.',

  // SUBSCRIPTION
  subscriptionExpired:    'Aboneliğin sona ermiş. Devam etmek için yenile.',
  subscriptionRequired:   'Bu özellik premium üyelere özel.',
  trialExpired:           'Deneme süren doldu. Devam etmek için bir plan seç.',

  // MIC / SPEECH
  micPermission:          'Mikrofon izni gerekli. Ayarlardan izin ver.',
  micNotReady:            'Ses özellikleri hazırlanıyor. Biraz bekle...',
  micNoInternet:          'Ses tanıma için internet gerekli 📶',
  micFailed:              'Sesini duyamadık. Tekrar dene.',

  // SESSIONS / DATA
  sessionSaveFailed:      'Sonuç kaydedilemedi. İnternet kontrol et.',
  loadFailed:             'Bilgiler yüklenemedi. Tekrar dene.',

  // GENERIC FALLBACK
  generic:                'Bir şeyler ters gitti. Tekrar dene.',
} as const

export type ErrorKey = keyof typeof ERROR_MESSAGES
