#!/usr/bin/env python3
"""
Generates the SQL seed file for categories + words.

Reads:  src/domain/words.data.ts (extracted lossless from FILE1_FOUNDATION.md)
Writes: supabase/seed/001_seed_content.sql

Deduplication rules (decided in Stage 1):
  çanta    → Okul (school bag)
  kitap    → Okul
  çiçek    → Doğa
  güneş    → Doğa
  ay       → Doğa
  yıldız   → Doğa
  bulut    → Doğa
  bisiklet → Araçlar
  balon    → Araçlar
"""
import re
import sys
from pathlib import Path

SOURCE = Path(__file__).resolve().parent.parent / "src" / "domain" / "words.data.ts"
OUT    = Path(__file__).resolve().parent.parent / "supabase" / "seed" / "001_seed_content.sql"

# Word -> canonical category. All other category appearances of these words are dropped.
DEDUP_CANONICAL = {
    "çanta":    "Okul",
    "kitap":    "Okul",
    "çiçek":    "Doğa",
    "güneş":    "Doğa",
    "ay":       "Doğa",
    "yıldız":   "Doğa",
    "bulut":    "Doğa",
    "bisiklet": "Araçlar",
    "balon":    "Araçlar",
}

# Category metadata: emoji + display order + free-tier flag.
# Free tier = first 3 categories (Hayvanlar, Meyveler, Renkler) per spec.
# This list MUST match the categories actually used in words.data.ts.
# Derived empirically: 22 categories.
CATEGORY_META = [
    # (name, emoji, is_premium)
    ("Hayvanlar",   "🐶", False),
    ("Meyveler",    "🍎", False),
    ("Renkler",     "🎨", False),
    ("Sebzeler",    "🥕", True),
    ("Rakamlar",    "🔢", True),
    ("Vücut",       "👤", True),
    ("Aile",        "👨‍👩‍👧", True),
    ("Yiyecekler",  "🍞", True),
    ("İçecekler",   "🥤", True),
    ("Giysiler",    "👕", True),
    ("Ev",          "🏠", True),
    ("Okul",        "🏫", True),
    ("Doğa",        "🌳", True),
    ("Meslekler",   "👨‍⚕️", True),
    ("Duygular",    "😊", True),
    ("Araçlar",     "🚗", True),
    ("Müzik",       "🎵", True),
    ("Nesneler",    "📦", True),
    ("Semboller",   "⭐", True),
    ("Eğlence",     "🎉", True),
    ("Mekanlar",    "📍", True),
    ("Sağlık",      "🩺", True),
]


def parse_words(source_text: str):
    """Yields dict per word literal in WORDS array."""
    # Match the body of each row literal: { kat:'X', word:'Y', emoji:'Z', syl:[...], n:N, first:'a', last:'b', rk:'c'|null }
    # We're tolerant to whitespace + the exact format the file uses.
    row_re = re.compile(
        r"\{\s*kat:\s*'([^']+)'\s*,"
        r"\s*word:\s*'([^']+)'\s*,"
        r"\s*emoji:\s*'([^']+)'\s*,"
        r"\s*syl:\s*\[([^\]]+)\]\s*,"
        r"\s*n:\s*(\d+)\s*,"
        r"\s*first:\s*'([^']+)'\s*,"
        r"\s*last:\s*'([^']+)'\s*,"
        r"\s*rk:\s*(?:'([^']*)'|null)\s*"
        r"\}"
    )
    for m in row_re.finditer(source_text):
        syl_raw = m.group(4)
        syllables = [s.strip().strip("'") for s in syl_raw.split(",") if s.strip()]
        yield {
            "kat":   m.group(1),
            "word":  m.group(2),
            "emoji": m.group(3),
            "syl":   syllables,
            "n":     int(m.group(5)),
            "first": m.group(6),
            "last":  m.group(7),
            "rk":    m.group(8) if m.group(8) is not None else None,
        }


def sql_escape(s: str) -> str:
    """Escape a string for a SQL literal. Doubles single quotes."""
    return s.replace("'", "''")


def sql_array(items):
    """Format a Python list as a Postgres text[] literal."""
    if not items:
        return "ARRAY[]::text[]"
    inner = ", ".join(f"'{sql_escape(x)}'" for x in items)
    return f"ARRAY[{inner}]"


def main():
    source_text = SOURCE.read_text(encoding="utf-8")
    raw_words = list(parse_words(source_text))
    print(f"  parsed {len(raw_words)} word rows from words.data.ts", file=sys.stderr)

    # Apply dedup
    seen = set()
    deduped = []
    dropped_count = 0
    for w in raw_words:
        canonical = DEDUP_CANONICAL.get(w["word"])
        if canonical is not None and w["kat"] != canonical:
            dropped_count += 1
            continue
        if w["word"] in seen:
            # Defensive: should not happen after canonical filter
            dropped_count += 1
            continue
        seen.add(w["word"])
        deduped.append(w)
    print(f"  dropped {dropped_count} duplicate rows -> {len(deduped)} unique words", file=sys.stderr)

    # Sanity: every category in our parsed words must exist in CATEGORY_META
    cats_in_data = sorted({w["kat"] for w in deduped})
    cats_in_meta = sorted({c[0] for c in CATEGORY_META})
    missing_in_meta = set(cats_in_data) - set(cats_in_meta)
    missing_in_data = set(cats_in_meta) - set(cats_in_data)
    if missing_in_meta:
        print(f"  WARN: categories in data but not in meta: {missing_in_meta}", file=sys.stderr)
    if missing_in_data:
        print(f"  WARN: categories in meta but not in data: {missing_in_data}", file=sys.stderr)

    # Build SQL
    out = []
    out.append("-- ════════════════════════════════════════════════════════════════════")
    out.append("--  Okuma Dedektifi — Seed 001: Categories + Words")
    out.append("--  Auto-generated by scripts/build-seed.py — DO NOT edit by hand.")
    out.append("--  Re-run: python3 scripts/build-seed.py")
    out.append("-- ════════════════════════════════════════════════════════════════════")
    out.append("")
    out.append(f"-- {len(CATEGORY_META)} categories, {len(deduped)} words.")
    out.append("")

    out.append("begin;")
    out.append("")

    # CATEGORIES
    out.append("-- ── CATEGORIES ─────────────────────────────────────────────────")
    out.append("insert into public.categories (name, emoji, display_order, is_premium) values")
    cat_rows = []
    for i, (name, emoji, is_premium) in enumerate(CATEGORY_META):
        cat_rows.append(f"  ('{sql_escape(name)}', '{emoji}', {i+1}, {str(is_premium).lower()})")
    out.append(",\n".join(cat_rows) + "\non conflict (name) do nothing;")
    out.append("")

    # WORDS
    out.append("-- ── WORDS ──────────────────────────────────────────────────────")
    out.append("-- Each word is inserted with a category lookup by name.")
    out.append("insert into public.words (category_id, word_text, emoji, syllables, syllable_count, first_letter, last_letter, rhyme_group, has_svg)")

    # Group by category for readability and emit in batches
    out.append("select cat.id, w.word_text, w.emoji, w.syllables, w.syllable_count, w.first_letter, w.last_letter, w.rhyme_group, w.has_svg")
    out.append("from (values")
    word_rows = []
    for w in deduped:
        rhyme_sql = f"'{sql_escape(w['rk'])}'" if w["rk"] else "null"
        word_rows.append(
            f"  ('{sql_escape(w['kat'])}', '{sql_escape(w['word'])}', '{w['emoji']}', "
            f"{sql_array(w['syl'])}, {w['n']}, '{sql_escape(w['first'])}', '{sql_escape(w['last'])}', {rhyme_sql}, false)"
        )
    out.append(",\n".join(word_rows))
    out.append(") as w(category_name, word_text, emoji, syllables, syllable_count, first_letter, last_letter, rhyme_group, has_svg)")
    out.append("join public.categories cat on cat.name = w.category_name")
    out.append("on conflict (word_text) do nothing;")
    out.append("")

    out.append("commit;")
    out.append("")
    out.append("-- ── Sanity checks (run these after the seed) ───────────────────")
    out.append("-- select count(*) as cat_count from public.categories;  -- expect " + str(len(CATEGORY_META)))
    out.append("-- select count(*) as word_count from public.words;      -- expect " + str(len(deduped)))
    out.append("")

    OUT.parent.mkdir(parents=True, exist_ok=True)
    OUT.write_text("\n".join(out), encoding="utf-8")
    print(f"  wrote {OUT}  ({OUT.stat().st_size} bytes)", file=sys.stderr)


if __name__ == "__main__":
    main()
