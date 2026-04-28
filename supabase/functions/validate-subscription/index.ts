/**
 * validate-subscription
 *
 * Verifies a user's subscription state with RevenueCat and writes the
 * result to profiles.subscription_status / subscription_expires.
 *
 * The mobile client triggers this after every purchase or restore, and
 * the app boots may also trigger it on a schedule. The server is the
 * source of truth — never trust the client's state.
 *
 * Auth:    any authenticated user (validates their OWN subscription).
 * Body:    {} (no input — uses the JWT to identify the user)
 * Returns: { status: 'free'|'trial'|'student'|'expert', expires_at: string|null }
 *
 * Env required:
 *   - SUPABASE_URL
 *   - SUPABASE_SERVICE_ROLE_KEY
 *   - SUPABASE_ANON_KEY
 *   - REVENUECAT_SECRET_KEY
 *
 * RevenueCat product IDs MUST match the entitlement names below:
 *   "okuma_student" → 'student' tier
 *   "okuma_expert"  → 'expert'  tier
 */

// import { handleCors, jsonResponse, errorResponse } from '../_shared/cors.ts'
// import { serviceClient, getUserId }                 from '../_shared/supabase.ts'

const REVENUECAT_BASE = 'https://api.revenuecat.com/v1'

type Tier = 'free' | 'trial' | 'student' | 'expert'

interface RcEntitlement {
  expires_date:    string | null
  product_identifier: string
  purchase_date:   string
}

interface RcSubscriber {
  subscriber: {
    entitlements: Record<string, RcEntitlement>
    original_app_user_id: string
  }
}

Deno.serve(async (req: Request): Promise<Response> => {
  const cors = handleCors(req)
  if (cors) return cors

  if (req.method !== 'POST') {
    return errorResponse('Method not allowed', 405)
  }

  // ── 1. Identify the caller ──
  const callerId = await getUserId(req)
  if (!callerId) return errorResponse('Unauthorized', 401)

  // ── 2. Ask RevenueCat for the subscriber state ──
  const rcKey = Deno.env.get('REVENUECAT_SECRET_KEY')
  if (!rcKey) return errorResponse('Subscription service not configured', 500)

  const rcRes = await fetch(`${REVENUECAT_BASE}/subscribers/${callerId}`, {
    headers: {
      'Authorization': `Bearer ${rcKey}`,
      'Content-Type':  'application/json',
    },
  })

  if (!rcRes.ok) {
    // 404 from RevenueCat = subscriber not found yet (no purchase). Treat as free.
    if (rcRes.status === 404) {
      const { tier, expires } = await applyTier(callerId, 'free', null)
      return jsonResponse({ status: tier, expires_at: expires })
    }
    console.error('[validate-subscription] RC error', rcRes.status, await rcRes.text())
    return errorResponse('Subscription provider error', 502)
  }

  const rcData = await rcRes.json() as RcSubscriber
  const ents   = rcData.subscriber.entitlements ?? {}

  // ── 3. Determine the tier from the active entitlements ──
  // Prefer "expert" if both happen to be active.
  const now = new Date()
  const isActive = (e: RcEntitlement) => !e.expires_date || new Date(e.expires_date) > now

  const expert  = ents['okuma_expert']
  const student = ents['okuma_student']

  let tier: Exclude<Tier, 'trial'> = 'free'
  let expires: string | null = null

  if (expert && isActive(expert)) {
    tier = 'expert'
    expires = expert.expires_date
  } else if (student && isActive(student)) {
    tier = 'student'
    expires = student.expires_date
  }

  // ── 4. Special case: do NOT downgrade an active trial to 'free' ──
  // If the user is still in their 7-day trial and has no paid sub, leave them on 'trial'.
  if (tier === 'free') {
    const sb = serviceClient()
    const { data: profile } = await sb
      .from('profiles')
      .select('subscription_status, subscription_expires')
      .eq('id', callerId)
      .single()

    if (profile?.subscription_status === 'trial'
        && profile.subscription_expires
        && new Date(profile.subscription_expires) > now) {
      // Trial still active — preserve it.
      return jsonResponse({ status: 'trial', expires_at: profile.subscription_expires })
    }
  }

  const result = await applyTier(callerId, tier, expires)
  return jsonResponse({ status: result.tier, expires_at: result.expires })
})

async function applyTier(
  userId:  string,
  tier:    Exclude<Tier, 'trial'>,
  expires: string | null,
): Promise<{ tier: Tier; expires: string | null }> {
  const sb = serviceClient()
  const { error } = await sb
    .from('profiles')
    .update({
      subscription_status:  tier,
      subscription_expires: expires,
    })
    .eq('id', userId)

  if (error) {
    console.error('[validate-subscription] DB update', error)
    throw new Error('DB update failed')
  }
  return { tier, expires }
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
