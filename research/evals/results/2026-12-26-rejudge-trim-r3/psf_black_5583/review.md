Diff read; checking the description's example against Python's bytes rules, then writing up.

Important: 1, Nit: 0, Pre-existing: 0

The code change looks right to me. `normalize_unicode_escape_sequences` (`src/black/strings.py:365-374`) is the only place that handles `STRING` leaves. Every `STRING` leaf reaches it, from `linegen.py:570` and from inside f-string replacement fields at `strings.py:382`. The new `is_bytes` early return at `strings.py:344-346` leaves `\u`, `\U` and `\N{}` alone in bytes, and `\x` is still lowercased, which keeps the value the same. The f-string-middle caller at `strings.py:410` doesn't need the flag, since Python has no bytes f-strings (`bf"..."` is a syntax error), so the default `False` is correct there. The CHANGES entry is under "Stable style", which fits: this rule is stable (`visit_STRING` calls it with no preview gate), and the change only affects inputs that used to crash. The test cases cover `\u`, `\U` and `\N{}` in bytes, `\x` mixed with `\N{}`, and the uppercase `B` prefix.

### Important

**The PR body's reproduction isn't valid Python, and it contradicts its own claim (`pr-body.md:7-18`)**

- The first example is `x = b'{"name": "é"}'`. Bytes literals may only contain ASCII, so CPython rejects this with `SyntaxError: bytes can only contain ASCII literal characters`. Black would report a parse error, not the "not equivalent to the source" error the body shows.
- The `--fast` output says it "silently changes the values", but it prints that same line unchanged: `x = b'{"name": "é"}'`. Only the `y = b"\N{bullet}"` → `b"\N{BULLET}"` line actually shows the bug.
- The source was probably something like `b'{"name": "\u00E9"}'` and got mangled into `é` somewhere along the way.

Why this would hold the merge: the body says the PR was written with Claude Code. This maintainer has turned down AI-written PRs for not being reviewed by the person submitting them: "we do expect you to look over what the AI did, that you've reviewed the code it writes, and that submitted PRs are up to our code standards" (cobaltt7 on #5407, #5372, #5370, #5151, per `policy.md`). A headline repro that doesn't parse, and whose output doesn't match its text, is exactly what that complaint is about. It also casts doubt on the body's other unverifiable claims (the 2,202-file run, "they fail on `main` with the error above").

Fix: replace `x` with a real escape such as `b'{"name": "\u00E9"}'`, check that the console output is what Black actually prints for both lines on `base`, or just keep the `\N{bullet}` example on its own.

I would merge the code as it is once the description is fixed.
