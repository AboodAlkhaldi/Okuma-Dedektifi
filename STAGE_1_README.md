# Stage 1 — Backend Setup

> **Read this top to bottom before doing anything.** Estimated time: 60–90 minutes if you've never used Supabase, 30 minutes if you have.

This stage stands up:
- A Supabase project (Postgres + Auth + Storage + Edge Functions)
- 5 migrations + 2 seed files (22 categories, 393 words, 17 character items)
- 3 Edge Functions (`generate-tts`, `validate-subscription`, `evaluate-pronunciation`)
- 1 HuggingFace Whisper Space (free, ZeroGPU)
- Google Cloud TTS API key
- RevenueCat account (paid product setup is in Stage 9 — for now we just create the keys)

**Total ongoing cost at MVP scale:** ₺0 / month. Everything is on free tiers.

---

## Step 0 — Prereqs on your machine

Install once:

```bash
# Supabase CLI (Mac / Linux)
brew install supabase/tap/supabase
# OR with npm:
npm install -g supabase

# Verify
supabase --version
```

You also need:
- A Google account (for Google Cloud TTS)
- A HuggingFace account (free, for Whisper)
- A RevenueCat account (free up to $10k/month MTR)

---

## Step 1 — Create the Supabase project (5 min)

1. Go to <https://supabase.com> → Sign up / Log in.
2. **New Project**:
   - Organization: your account
   - Name: `okuma-dedektifi`
   - Database password: **Generate a strong one and save it in your password manager.** You'll need it for direct DB access.
   - Region: **Frankfurt (eu-central-1)** ← closest to Turkey, GDPR-friendly
   - Pricing plan: Free
3. Wait ~2 minutes for provisioning.
4. Copy these 4 values from **Project Settings → API**:
   - Project URL — `https://YOUR-REF.supabase.co`
   - `anon` public key — safe to ship in the app
   - `service_role` secret key — **NEVER ship in the app; only use on the server**
   - Project ref — the `YOUR-REF` part of the URL

Save them somewhere. You'll paste them in Steps 4, 6, and into your app's `.env` later.

---

## Step 2 — Apply the migrations (5 min)

You have two options.

### Option A — Supabase Dashboard (easiest, recommended for first time)

1. Open your project → **SQL Editor** → **New query**
2. Paste **`supabase/migrations/001_initial_schema.sql`** in full
3. Click **Run** — should see `Success. No rows returned`
4. Repeat for `002_character_system.sql`, `003_assignments.sql`, `004_teacher_notes.sql`, `005_storage.sql`
5. Then paste and run `supabase/seed/001_seed_content.sql`
6. Then `supabase/seed/002_seed_character_items.sql`

### Option B — Supabase CLI (preferred for repeatability)

```bash
cd okuma-dedektifi  # your project root

# Initialize Supabase locally
supabase init  # creates supabase/config.toml — keep it

# Link to your remote project
supabase link --project-ref YOUR-REF

# Push migrations
supabase db push

# Seed (run from psql or the dashboard SQL editor; CLI doesn't auto-seed)
psql "postgresql://postgres:YOUR-PASSWORD@db.YOUR-REF.supabase.co:5432/postgres" \
  -f supabase/seed/001_seed_content.sql \
  -f supabase/seed/002_seed_character_items.sql
```

### Verify in the dashboard

Go to **Table Editor** and check:
- `categories` has 22 rows
- `words` has 393 rows
- `character_items` has 17 rows
- All other tables are empty

Or run in **SQL Editor**:

```sql
select 'categories' as t, count(*) from public.categories union all
select 'words',           count(*) from public.words union all
select 'items',           count(*) from public.character_items;
```

Expected: 22, 393, 17.

---

## Step 3 — Set up the HuggingFace Whisper Space (15 min)

This is the speech recognition backend. Free, runs on ZeroGPU.

### 3.1 Generate the shared secret

```bash
openssl rand -base64 32
```

Save the output. Same value goes in TWO places:
- The HF Space's `SHARED_SECRET_TOKEN` env var
- Supabase Edge Functions' `WHISPER_SECRET_TOKEN` secret (Step 4.4)

### 3.2 Create the Space

1. <https://huggingface.co> → log in → top-right avatar → **New Space**
2. Name: `okuma-whisper` (or anything)
3. License: MIT
4. **SDK:** Gradio
5. **Space hardware:** **ZeroGPU** (FREE — requires HF Pro? No: ZeroGPU is on the free tier with usage limits)
6. Visibility: Public (the secret token gates access; the URL being public is fine)
7. Create Space

### 3.3 Upload the files

Two files from `whisper-space/` in this stage zip:
- `app.py`
- `requirements.txt`

You can either:
- Use the HF web UI: in the Space, click **Files** → **+ Add file** → upload both
- Or `git clone` the Space and push:
  ```bash
  git clone https://huggingface.co/spaces/YOUR-USERNAME/okuma-whisper
  cd okuma-whisper
  cp /path/to/whisper-space/app.py .
  cp /path/to/whisper-space/requirements.txt .
  git add .
  git commit -m "initial: whisper turbo + token gate"
  git push
  ```

### 3.4 Set the secret

In the Space → **Settings** → **Variables and Secrets** → **New secret**:
- Name: `SHARED_SECRET_TOKEN`
- Value: the openssl output from Step 3.1

Save. The Space will rebuild (1–3 min).

### 3.5 Test it

Once the Space shows "Running":
1. Open the Space URL — you'll see the Gradio UI
2. Upload a short Turkish recording or use the mic
3. Enter language `tr` and the secret token
4. Click Submit — should see `{"transcript": "..."}`

If you get `unauthorized`, the token doesn't match. If `processing failed`, check the logs (Settings → Logs).

The endpoint URL for Edge Functions is:
```
https://YOUR-USERNAME-okuma-whisper.hf.space/api/transcribe
```

---

## Step 4 — Set up the Google Cloud TTS API key (10 min)

1. Go to <https://console.cloud.google.com>
2. Create a new project (or use an existing one): name it `okuma-dedektifi`
3. **APIs & Services → Library** → search "Cloud Text-to-Speech API" → **Enable**
4. **APIs & Services → Credentials** → **+ Create credentials** → **API key**
5. Copy the key. Click **Restrict key**:
   - **API restrictions** → "Restrict key" → check only "Cloud Text-to-Speech API"
   - Save
6. **Billing:** Google requires billing enabled even for the free tier. Add a card. The first 1M chars/month of WaveNet is free; you'll use ~2.5K chars total.

Save the API key — it's `GOOGLE_TTS_API_KEY` in Step 4.4.

---

## Step 5 — Set up RevenueCat (10 min, can be skipped until Stage 9)

You can defer this until Stage 9 (subscription stage). If you do it now:

1. <https://www.revenuecat.com> → sign up (free)
2. **+ New project** → "Okuma Dedektifi"
3. Add iOS and Android apps (placeholder bundle IDs OK; you'll fix them in Stage 9)
4. **Settings → API keys**:
   - Copy the iOS public key → `EXPO_PUBLIC_REVENUECAT_IOS` in your app `.env`
   - Copy the Android public key → `EXPO_PUBLIC_REVENUECAT_ANDROID`
   - Copy the **secret API v1 key** → `REVENUECAT_SECRET_KEY` in Edge Function env (Step 4.4)
5. **Products** (do these in Stage 9 when you create App Store / Play Store products):
   - `okuma_student` ← entitlement name used in Edge Function
   - `okuma_expert` ← entitlement name used in Edge Function

**Pricing — your decision (locked in Stage 1):**
| Product | Monthly | Yearly | Yearly displayed as |
|---|---|---|---|
| Student | ₺99/ay | ₺499/yıl | "5 ay bedava!" |
| Expert  | ₺399/ay | ₺2,399/yıl | "2 ay bedava!" |

> **How to change prices later:** Just update them in App Store Connect / Google Play Console (those are the real source of truth) and in RevenueCat (which mirrors them). No app code change needed. The app reads prices from RevenueCat at runtime.

---

## Step 6 — Configure Edge Function secrets (5 min)

Edge Functions need 4–5 server-only env vars. Set them with the Supabase CLI:

```bash
supabase secrets set \
  GOOGLE_TTS_API_KEY="<from Step 4>" \
  WHISPER_HF_ENDPOINT="https://YOUR-USERNAME-okuma-whisper.hf.space/api/transcribe" \
  WHISPER_SECRET_TOKEN="<from Step 3.1, same value as HF>" \
  REVENUECAT_SECRET_KEY="<from Step 5>"
```

(`SUPABASE_URL`, `SUPABASE_ANON_KEY`, `SUPABASE_SERVICE_ROLE_KEY` are auto-injected by the platform.)

Or via dashboard: **Project Settings → Edge Functions → Secrets**.

Verify:
```bash
supabase secrets list
```

---

## Step 7 — Deploy the Edge Functions (5 min)

```bash
supabase functions deploy generate-tts
supabase functions deploy validate-subscription
supabase functions deploy evaluate-pronunciation
```

Each deploy takes ~30s. Verify at **Edge Functions** in the dashboard — you should see all three.

### Smoke test `generate-tts`

You need an admin user to call this. For now we'll create one manually:

```sql
-- In SQL Editor:
-- Create a fake-trigger user. Real users will sign up through the app.
-- Replace the email with yours.
-- (skip this if you want to wait until Stage 2 when register works)

-- Step A: sign up via the dashboard
--   Authentication → Users → Add user → Send invite
--   Use your real email, you'll receive a verification link.

-- Step B: after verifying, elevate to admin:
update public.profiles set role = 'admin' where email = 'YOUR-EMAIL';
```

Then:
```bash
# Get an access token by logging in via the API
ACCESS_TOKEN=$(curl -s -X POST \
  "https://YOUR-REF.supabase.co/auth/v1/token?grant_type=password" \
  -H "apikey: YOUR-ANON-KEY" \
  -H "Content-Type: application/json" \
  -d '{"email":"YOUR-EMAIL","password":"YOUR-PASSWORD"}' \
  | python3 -c 'import sys,json; print(json.load(sys.stdin)["access_token"])')

# Get a word ID
WORD_ID=$(curl -s "https://YOUR-REF.supabase.co/rest/v1/words?select=id&limit=1&word_text=eq.kalem" \
  -H "apikey: YOUR-ANON-KEY" -H "Authorization: Bearer $ACCESS_TOKEN" \
  | python3 -c 'import sys,json; print(json.load(sys.stdin)[0]["id"])')

# Call generate-tts
curl -s -X POST "https://YOUR-REF.supabase.co/functions/v1/generate-tts" \
  -H "Authorization: Bearer $ACCESS_TOKEN" \
  -H "Content-Type: application/json" \
  -d "{\"word_id\":\"$WORD_ID\"}"
```

Expected: `{"audio_url":"https://YOUR-REF.supabase.co/storage/v1/object/public/audio/words/...mp3","cached":false}`

Open that URL in a browser — you should hear a Turkish voice say "kalem".

### Smoke test `evaluate-pronunciation`

```bash
# Record yourself saying "kalem" and save as test.m4a (or .wav)
curl -s -X POST "https://YOUR-REF.supabase.co/functions/v1/evaluate-pronunciation" \
  -H "Authorization: Bearer $ACCESS_TOKEN" \
  -F "audio=@test.m4a" \
  -F "expected=kalem"
```

Expected: `{"transcript":"kalem","similarity":1,"verdict":"correct"}` (or close).

---

## Step 8 — Bulk generate TTS for all 393 words (15 min)

Once `generate-tts` works, run the bulk script:

```bash
export SUPABASE_URL="https://YOUR-REF.supabase.co"
export SUPABASE_ANON_KEY="YOUR-ANON-KEY"
export ADMIN_EMAIL="YOUR-EMAIL"
export ADMIN_PASSWORD="YOUR-PASSWORD"

# First a dry-run to see what will be processed
python3 scripts/bulk-generate-tts.py --dry-run

# Then for real (~5 min, 393 calls)
python3 scripts/bulk-generate-tts.py
```

Expected output:
```
✓ [  1/393] kalem                → 200
✓ [  2/393] silgi                → 200
...
✓ [393/393] zaman                → 200

Done. ok=393 fail=0
```

Verify in the dashboard → **Storage → audio** — you should see 393 files in `words/`.

Cost: ~$0.04 from Google TTS. (Yes, four cents.)

---

## Stage 1 gate — done when

Tick all of these:

- [ ] All 5 migrations applied without error
- [ ] Both seed files loaded (22 / 393 / 17 counts verified)
- [ ] HuggingFace Whisper Space deployed and shows "Running"
- [ ] Manually tested transcription in HF Space's Gradio UI
- [ ] Edge Function secrets set (`supabase secrets list` shows 4 keys + the 3 auto-injected)
- [ ] All 3 Edge Functions deployed and visible in dashboard
- [ ] `generate-tts` smoke test returned a real audio URL and you heard the audio
- [ ] `evaluate-pronunciation` smoke test returned a sensible verdict
- [ ] Bulk TTS finished with `ok=393 fail=0`
- [ ] Storage `audio/words/` has 393 files

When all are checked → tell me **"Stage 1 done, go to Stage 2"** and I deliver the app scaffold + auth.

---

## Troubleshooting

**Migration 002 fails with "function set_updated_at does not exist"**
→ You ran 002 before 001. Re-run 001 first.

**`generate-tts` returns 403 Forbidden**
→ Your user has `role = 'student'`, not `'admin'`. Run `update public.profiles set role = 'admin' where email = '...';` in the SQL editor.

**`evaluate-pronunciation` returns 502 "Speech recognition failed"**
→ Check HF Space logs (Settings → Logs). Common causes:
- Token mismatch — re-check `WHISPER_SECRET_TOKEN` matches the HF `SHARED_SECRET_TOKEN`
- Space sleeping — first call after idle wakes it (~10s), subsequent are fast
- ZeroGPU quota exceeded — wait, or upgrade to a paid HF plan

**Bulk TTS rate-limited**
→ The 0.05s delay between calls usually keeps Google happy. If you hit limits, lower with `--limit 50` and run multiple times.

**Want to wipe and start over**
→ In SQL editor: `drop schema public cascade; create schema public; grant all on schema public to postgres, anon, authenticated, service_role;` Then re-run all migrations + seeds. (Storage files persist — delete via the Storage UI or `supabase storage rm` if needed.)
