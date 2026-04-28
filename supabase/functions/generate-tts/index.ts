/**
 * generate-tts
 *
 * Generates TTS audio for a Turkish word using Google Cloud Text-to-Speech,
 * uploads it to the `audio` bucket, and updates words.audio_url.
 *
 * Auth:    admin only (server checks role via service client).
 * Caller:  admin app code, or a one-shot bulk-generation script.
 *
 * Body:    { word_id: string }
 * Returns: { audio_url: string }
 *
 * Env required:
 *   - SUPABASE_URL
 *   - SUPABASE_SERVICE_ROLE_KEY
 *   - SUPABASE_ANON_KEY
 *   - GOOGLE_TTS_API_KEY
 */

// import { handleCors, jsonResponse, errorResponse } from '../_shared/cors'
// import { serviceClient, getUserId }                 from '../_shared/supabase'

const TTS_ENDPOINT = 'https://texttospeech.googleapis.com/v1/text:synthesize'
const VOICE_NAME   = 'tr-TR-Wavenet-B'  // Male, warm tone. Swap to -A for female.
const SAMPLE_RATE  = 24000

interface RequestBody {
  word_id: string
}

interface TTSResponse {
  audioContent: string  // base64-encoded MP3
}

Deno.serve(async (req: Request): Promise<Response> => {
  const cors = handleCors(req)
  if (cors) return cors

  if (req.method !== 'POST') {
    return errorResponse('Method not allowed', 405)
  }

  // ── 1. Authenticate the caller ──
  const callerId = await getUserId(req)
  if (!callerId) return errorResponse('Unauthorized', 401)

  const sb = serviceClient()
  const { data: profile, error: profileErr } = await sb
    .from('profiles')
    .select('role')
    .eq('id', callerId)
    .single()

  if (profileErr || !profile) return errorResponse('Profile not found', 404)
  if (profile.role !== 'admin') return errorResponse('Forbidden', 403)

  // ── 2. Parse + validate input ──
  let body: RequestBody
  try {
    body = await req.json() as RequestBody
  } catch {
    return errorResponse('Invalid JSON body', 400)
  }

  if (!body.word_id || typeof body.word_id !== 'string') {
    return errorResponse('word_id is required', 400)
  }

  // ── 3. Fetch the word ──
  const { data: word, error: wordErr } = await sb
    .from('words')
    .select('id, word_text, audio_url')
    .eq('id', body.word_id)
    .single()

  if (wordErr || !word) return errorResponse('Word not found', 404)

  // Idempotency: if audio already exists, return it without re-charging Google.
  if (word.audio_url) {
    return jsonResponse({ audio_url: word.audio_url, cached: true })
  }

  // ── 4. Call Google TTS ──
  const apiKey = Deno.env.get('GOOGLE_TTS_API_KEY')
  if (!apiKey) return errorResponse('TTS not configured', 500)

  const ttsRes = await fetch(`${TTS_ENDPOINT}?key=${apiKey}`, {
    method:  'POST',
    headers: { 'Content-Type': 'application/json' },
    body: JSON.stringify({
      input:       { text: word.word_text },
      voice:       { languageCode: 'tr-TR', name: VOICE_NAME },
      audioConfig: { audioEncoding: 'MP3', sampleRateHertz: SAMPLE_RATE, speakingRate: 0.95 },
    }),
  })

  if (!ttsRes.ok) {
    const detail = await ttsRes.text()
    console.error('[generate-tts] Google TTS error', ttsRes.status, detail)
    return errorResponse('TTS provider error', 502)
  }

  const ttsData = await ttsRes.json() as TTSResponse
  if (!ttsData.audioContent) return errorResponse('TTS returned no audio', 502)

  const audioBytes = Uint8Array.from(atob(ttsData.audioContent), c => c.charCodeAt(0))

  // ── 5. Upload to Storage ──
  const path = `words/${word.id}.mp3`
  const { error: uploadErr } = await sb.storage
    .from('audio')
    .upload(path, audioBytes, { contentType: 'audio/mpeg', upsert: true })

  if (uploadErr) {
    console.error('[generate-tts] Storage upload error', uploadErr)
    return errorResponse('Storage upload failed', 500)
  }

  const { data: urlData } = sb.storage.from('audio').getPublicUrl(path)
  const audioUrl = urlData.publicUrl

  // ── 6. Update the word row ──
  const { error: updateErr } = await sb
    .from('words')
    .update({ audio_url: audioUrl })
    .eq('id', word.id)

  if (updateErr) {
    console.error('[generate-tts] Word update error', updateErr)
    return errorResponse('DB update failed', 500)
  }

  return jsonResponse({ audio_url: audioUrl, cached: false })
})



/**
 * Shared CORS headers for Edge Functions.
 * The mobile app calls functions from the device, so we allow all origins.
 * For browser-based admin UI later, restrict to specific origins via env.
 */

export const corsHeaders = {
  'Access-Control-Allow-Origin':  '*',
  'Access-Control-Allow-Headers': 'authorization, x-client-info, apikey, content-type',
  'Access-Control-Allow-Methods': 'POST, OPTIONS',
}

export function handleCors(req: Request): Response | null {
  if (req.method === 'OPTIONS') {
    return new Response('ok', { headers: corsHeaders })
  }
  return null
}

export function jsonResponse(body: unknown, status = 200): Response {
  return new Response(JSON.stringify(body), {
    status,
    headers: { ...corsHeaders, 'Content-Type': 'application/json' },
  })
}

export function errorResponse(message: string, status = 400): Response {
  return jsonResponse({ error: message }, status)
}


/**
 * Supabase client helpers for Edge Functions.
 *
 * Two clients:
 *   - serviceClient(): bypasses RLS — use for trusted server logic
 *                      (writing audio_url, creating notifications, etc.)
 *   - userClient(req): respects RLS using the caller's JWT —
 *                      use for actions that should be on behalf of the user.
 */

import { createClient, SupabaseClient } from 'https://esm.sh/@supabase/supabase-js@2'

export function serviceClient(): SupabaseClient {
  const url  = Deno.env.get('SUPABASE_URL')
  const key  = Deno.env.get('SUPABASE_SERVICE_ROLE_KEY')
  if (!url || !key) {
    throw new Error('SUPABASE_URL or SUPABASE_SERVICE_ROLE_KEY missing in Edge Function env')
  }
  return createClient(url, key, {
    auth: { persistSession: false, autoRefreshToken: false },
  })
}

export function userClient(req: Request): SupabaseClient {
  const url  = Deno.env.get('SUPABASE_URL')
  const anon = Deno.env.get('SUPABASE_ANON_KEY')
  if (!url || !anon) {
    throw new Error('SUPABASE_URL or SUPABASE_ANON_KEY missing in Edge Function env')
  }
  const auth = req.headers.get('Authorization') ?? ''
  return createClient(url, anon, {
    global:  { headers: { Authorization: auth } },
    auth:    { persistSession: false, autoRefreshToken: false },
  })
}

/** Returns the auth.uid() for the JWT in the request, or null if unauthenticated. */
export async function getUserId(req: Request): Promise<string | null> {
  const client = userClient(req)
  const { data } = await client.auth.getUser()
  return data.user?.id ?? null
}
