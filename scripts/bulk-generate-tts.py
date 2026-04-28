#!/usr/bin/env python3
"""
Bulk-generates TTS audio for every word in the database that lacks audio_url.

Usage:
  export SUPABASE_URL=https://your-project.supabase.co
  export SUPABASE_ANON_KEY=...
  export ADMIN_EMAIL=admin@example.com
  export ADMIN_PASSWORD=...
  python3 scripts/bulk-generate-tts.py [--limit N] [--dry-run]

How it works:
  1. Logs in as the admin (so the Edge Function authorizes the call).
  2. SELECTs words WHERE audio_url IS NULL.
  3. POSTs to generate-tts for each.
  4. Idempotent — safe to re-run; words already with audio are skipped server-side.

Note: Google TTS Wavenet costs ~$0.000016 per character. 393 words at ~6 chars
average = ~2360 characters total = ~$0.04 for the whole word bank. Negligible.
"""
import argparse
import os
import sys
import time
import urllib.request
import urllib.parse
import json


def env(name: str, required: bool = True) -> str:
    val = os.environ.get(name)
    if required and not val:
        sys.exit(f"missing env var: {name}")
    return val or ""


def http_post(url: str, headers: dict, body: dict) -> tuple[int, dict]:
    data = json.dumps(body).encode("utf-8")
    req = urllib.request.Request(url, data=data, headers={**headers, "Content-Type": "application/json"})
    try:
        with urllib.request.urlopen(req, timeout=30) as r:
            return r.status, json.loads(r.read().decode("utf-8"))
    except urllib.error.HTTPError as e:
        try:
            return e.code, json.loads(e.read().decode("utf-8"))
        except Exception:
            return e.code, {"error": str(e)}


def http_get(url: str, headers: dict) -> tuple[int, list]:
    req = urllib.request.Request(url, headers=headers)
    with urllib.request.urlopen(req, timeout=30) as r:
        return r.status, json.loads(r.read().decode("utf-8"))


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--limit", type=int, default=0, help="cap number of calls (0 = no limit)")
    ap.add_argument("--dry-run", action="store_true", help="list pending words, don't call TTS")
    args = ap.parse_args()

    base   = env("SUPABASE_URL").rstrip("/")
    anon   = env("SUPABASE_ANON_KEY")
    email  = env("ADMIN_EMAIL")
    pwd    = env("ADMIN_PASSWORD")

    # 1. Login to get a JWT
    print("→ authenticating ...", file=sys.stderr)
    status, body = http_post(
        f"{base}/auth/v1/token?grant_type=password",
        headers={"apikey": anon},
        body={"email": email, "password": pwd},
    )
    if status != 200:
        sys.exit(f"login failed: {status} {body}")
    jwt = body.get("access_token")
    if not jwt:
        sys.exit(f"no access_token in login response: {body}")

    auth_headers = {"apikey": anon, "Authorization": f"Bearer {jwt}"}

    # 2. Fetch words lacking audio
    print("→ fetching words with no audio ...", file=sys.stderr)
    qs = urllib.parse.urlencode({"select": "id,word_text", "audio_url": "is.null", "is_active": "eq.true"})
    status, words = http_get(f"{base}/rest/v1/words?{qs}", auth_headers)
    if status != 200:
        sys.exit(f"fetch failed: {status} {words}")

    print(f"  {len(words)} words pending", file=sys.stderr)
    if args.limit:
        words = words[:args.limit]
        print(f"  capped to {len(words)} (--limit)", file=sys.stderr)

    if args.dry_run:
        for w in words:
            print(f"  would generate: {w['word_text']:20} ({w['id']})")
        return

    # 3. Call generate-tts per word
    ok = 0
    fail = 0
    for i, w in enumerate(words, 1):
        status, body = http_post(
            f"{base}/functions/v1/generate-tts",
            headers=auth_headers,
            body={"word_id": w["id"]},
        )
        cached = body.get("cached") if isinstance(body, dict) else None
        marker = "✓" if status == 200 else "✗"
        cache  = " (cached)" if cached else ""
        print(f"{marker} [{i:3}/{len(words)}] {w['word_text']:20} → {status}{cache}", flush=True)
        if status == 200:
            ok += 1
        else:
            fail += 1
            print(f"      err: {body}", flush=True)
        # Be polite to Google TTS
        time.sleep(0.05)

    print(f"\nDone. ok={ok} fail={fail}")


if __name__ == "__main__":
    main()
