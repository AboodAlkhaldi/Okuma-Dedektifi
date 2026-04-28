/**
 * evaluate-pronunciation
 *
 * Proxies a user's recorded audio to a self-hosted Whisper space on
 * HuggingFace ZeroGPU, computes a similarity score against the expected
 * Turkish word, and returns the result.
 *
 * The client (mobile app) NEVER calls HuggingFace directly — it only knows
 * about this Edge Function. The HF endpoint URL and bearer token live as
 * server-only env vars.
 *
 * Auth:    any authenticated user.
 * Body:    multipart/form-data with fields:
 *            - audio:    Blob (audio/m4a or audio/wav)
 *            - expected: string (the word the child was asked to say)
 * Returns: { transcript: string, similarity: number, verdict: 'correct'|'close'|'wrong' }
 *
 * Env required:
 *   - WHISPER_HF_ENDPOINT   (e.g. https://username-okuma-whisper.hf.space/transcribe)
 *   - WHISPER_SECRET_TOKEN  (matches the token the HF Space expects)
 */

// import { handleCors, jsonResponse, errorResponse } from '../_shared/cors.ts'
// import { getUserId }                                from '../_shared/supabase.ts'

// Mirror of constants.ts so we don't need a runtime fetch.
const THRESHOLD_CORRECT = 0.80
const THRESHOLD_CLOSE   = 0.50
const MAX_AUDIO_BYTES   = 5 * 1024 * 1024 // 5 MB hard cap

type Verdict = 'correct' | 'close' | 'wrong'

Deno.serve(async (req: Request): Promise<Response> => {
  const cors = handleCors(req)
  if (cors) return cors

  if (req.method !== 'POST') {
    return errorResponse('Method not allowed', 405)
  }

  // ── 1. Authenticate ──
  const callerId = await getUserId(req)
  if (!callerId) return errorResponse('Unauthorized', 401)

  // ── 2. Parse multipart body ──
  let form: FormData
  try {
    form = await req.formData()
  } catch {
    return errorResponse('Invalid multipart body', 400)
  }

  const audio    = form.get('audio')
  const expected = form.get('expected')

  if (audio === null || typeof audio === 'string') {
    return errorResponse('audio file required', 400)
  }
  // audio is now FormDataEntryValue & not string & not null  →  File
  if (typeof expected !== 'string' || expected.trim().length === 0) {
    return errorResponse('expected word required', 400)
  }
  if (audio.size > MAX_AUDIO_BYTES) {
    return errorResponse('audio too large', 413)
  }

  // ── 3. Forward to HuggingFace Whisper Space ──
  const endpoint = Deno.env.get('WHISPER_HF_ENDPOINT')
  const token    = Deno.env.get('WHISPER_SECRET_TOKEN')
  if (!endpoint || !token) {
    return errorResponse('Speech recognition not configured', 500)
  }

  const upstream = new FormData()
  upstream.append('audio', audio, 'recording.m4a')
  upstream.append('language', 'tr')

  const hfRes = await fetch(endpoint, {
    method:  'POST',
    headers: { 'Authorization': `Bearer ${token}` },
    body:    upstream,
  })

  if (!hfRes.ok) {
    const detail = await hfRes.text()
    console.error('[evaluate-pronunciation] HF error', hfRes.status, detail)
    return errorResponse('Speech recognition failed', 502)
  }

  const { transcript } = await hfRes.json() as { transcript: string }
  if (typeof transcript !== 'string') {
    return errorResponse('Invalid HF response', 502)
  }

  // ── 4. Compute similarity ──
  const similarity = computeSimilarity(transcript, expected)
  const verdict: Verdict =
    similarity >= THRESHOLD_CORRECT ? 'correct' :
    similarity >= THRESHOLD_CLOSE   ? 'close'   :
    'wrong'

  return jsonResponse({
    transcript: transcript.trim(),
    similarity: Number(similarity.toFixed(3)),
    verdict,
  })
})

// ─── Similarity ─────────────────────────────────────────────────────
/**
 * Normalized Levenshtein-based similarity for Turkish words.
 * 1.0 = exact (after normalization), 0.0 = totally different.
 *
 * We normalize aggressively because Whisper sometimes returns punctuation,
 * capitalization, or auto-corrections (e.g. "Kalem." instead of "kalem").
 */
function computeSimilarity(a: string, b: string): number {
  const na = normalize(a)
  const nb = normalize(b)
  if (na.length === 0 && nb.length === 0) return 1
  if (na.length === 0 || nb.length === 0) return 0
  if (na === nb) return 1

  const distance = levenshtein(na, nb)
  const maxLen   = Math.max(na.length, nb.length)
  return 1 - (distance / maxLen)
}

function normalize(s: string): string {
  return s
    .toLocaleLowerCase('tr-TR')        // Turkish-aware lowercasing (İ → i, I → ı)
    .replace(/[^\p{L}\p{N}]/gu, '')    // strip punctuation/spaces, keep letters/digits
    .trim()
}

function levenshtein(a: string, b: string): number {
  const m = a.length
  const n = b.length
  if (m === 0) return n
  if (n === 0) return m

  let prev = Array.from({ length: n + 1 }, (_, j) => j)
  let curr = new Array<number>(n + 1)

  for (let i = 1; i <= m; i++) {
    curr[0] = i
    for (let j = 1; j <= n; j++) {
      const cost = a[i - 1] === b[j - 1] ? 0 : 1
      curr[j] = Math.min(
        curr[j - 1] + 1,        // insertion
        prev[j]     + 1,        // deletion
        prev[j - 1] + cost,     // substitution
      )
    }
    [prev, curr] = [curr, prev]
  }

  return prev[n]
}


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
