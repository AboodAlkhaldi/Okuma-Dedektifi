# Known issues in the extracted content

These were found by running `tsc --strict` on the extracted files.
They exist in your original `FILE1_FOUNDATION.md` — I left them as-is to preserve fidelity, but they MUST be fixed before Stage 3 can pass its gate.

## Issue 1: `gen-tamamla.ts` and `gen-tamamla-bastan.ts` — type predicate fails strict mode

### Symptom

```
src/domain/generators/gen-tamamla.ts(24,23): error TS2677: A type predicate's
type must be assignable to its parameter's type.
  Type 'Question' is not assignable to type
  '{ id: string; word: Word; options: string[]; correct: string; prompt: string; }'.
    Types of property 'options' are incompatible.
      Type 'string[] | undefined' is not assignable to type 'string[]'.
```

### Root cause

`Question.options` is declared as `options?: string[]` (optional) in
`src/domain/types/module.types.ts`, but the literal returned in the generator
hardcodes `options: string[]`. The type predicate `(q): q is Question`
then claims the wider type is assignable to the narrower one, which TS rejects.

### Fix (apply to BOTH files)

In `gen-tamamla.ts` and `gen-tamamla-bastan.ts`, change the trailing `.filter`:

```ts
// OLD (broken):
}).filter((q): q is Question => q !== null)

// NEW (fixed):
}).filter((q): q is NonNullable<typeof q> => q !== null)
```

Or, equivalently and more readably:

```ts
// OLD:
return shuffle(multi).slice(0, 20).map((word, i) => {
  // ...
  if (wrong.length < 3) return null
  return { ... }
}).filter((q): q is Question => q !== null)

// NEW:
const out: Question[] = []
for (const [i, word] of shuffle(multi).slice(0, 20).entries()) {
  const stem = word.syl[0]
  const correct = word.word
  const wrong = shuffle(multi.filter(w =>
    w.word !== word.word && !w.word.startsWith(stem)
  )).slice(0, 3).map(w => w.word)
  if (wrong.length < 3) continue
  out.push({
    id:      qid('tm', i),
    word,
    options: shuffle([correct, ...wrong]),
    correct,
    prompt:  `"${stem}___" — hangi kelime?`,
  })
}
return out
```

The for-loop version is also easier to debug. Pick whichever you prefer; both work.

---

## Issue 2: word count + 9 duplicate words

Your `MASTER_PLAN_v3.md`, `AI_AGENT_PROMPT.md`, and `FILE1_FOUNDATION.md` header comments all say **"402 words"**.
The actual `WORDS` array in `src/domain/words.data.ts` has **403 entries** — and **9 of them are duplicates** across categories:

```
ay       (appears 2×)
balon    (appears 2×)
bisiklet (appears 2×)
bulut    (appears 2×)
güneş    (appears 2×)
kitap    (appears 2×)
yıldız   (appears 2×)
çanta    (appears 2×)
çiçek    (appears 2×)
```

So the unique count is 403 − 9 = **394 unique words**.

This matters because:

- The seed migration uses `word_text` as a logical key. If you keep duplicates, you need a composite key `(category_id, word_text)` — which is fine, but the schema must be set up that way.
- Some generators (e.g. `genUyak`, `genIlkSes`) deduplicate on `w.word` and may behave unexpectedly with duplicates.

**Decision needed in Stage 1 (before seeding):** Pick one:

- **(A)** Keep duplicates. Each word can appear in multiple categories (e.g. `'çiçek'` in both `Doğa` and `Renkler`). Schema uses `(category_id, word_text)` composite uniqueness.
- **(B)** Remove duplicates. Pick which category each shared word belongs to. Update the count in all docs/comments to **394**.

To find which category each duplicate is in:
```bash
grep -nP "word:'(ay|balon|bisiklet|bulut|güneş|kitap|yıldız|çanta|çiçek)'" src/domain/words.data.ts
```

---

## Issue 3: SVGs are placeholders

The header of `src/domain/svg.data.ts` says:

> "These are placeholder SVGs. Replace with real illustrations."

The 82 SVGs in there are simple geometric primitives (circles + rectangles), not real illustrations of the words. The app will render them but they don't visually represent the words.

**Phase 2 task:** commission real SVGs (or download from a free icon set like Twemoji / Open Doodles). For MVP, the placeholders are acceptable because the emoji fallback (`Word.emoji`) is also shown.

No code change needed — just be aware.
