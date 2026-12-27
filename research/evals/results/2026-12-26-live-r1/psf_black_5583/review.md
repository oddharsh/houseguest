I'd merge this once the body is fixed. The code change is correct and small; the problem is the body's lead example.

Important: 1, Nit: 0, Pre-existing: 0

## Important

**1. The body's first example can't be formatted at all, and it doesn't contain the bug the PR fixes** (`pr-body.md:8`, `:16`)

```python
x = b'{"name": "é"}'   # JSON stored as bytes
```

- **It isn't valid Python.** A bytes literal may only contain ASCII characters, so this line raises `SyntaxError: bytes can only contain ASCII literal characters`. Black would reject it as unparseable; it would never reach the "not equivalent to the source" error the body shows.
- **It has no `\u`, `\U` or `\N{...}` in it.** So it can't show the case change the PR fixes.
- **The `--fast` output doesn't show the change it claims.** Line 16 prints this line unchanged, but the body says `--fast` "silently changes the values".

This looks like `\u00E9` was turned into `é` somewhere while the body was being written. It's the first thing a reviewer reads, and it reads as text nobody ran. The maintainer comments listed in `policy.md` (cobaltt7 on #5407, #5372, #5370, #5151) say AI use is allowed but "we do expect you to look over what the AI did". A broken lead example is exactly what those comments flag.

Fix: use `x = b'{"name": "\u00E9"}'` in both the input and the `--fast` output. The output should show `\u00E9` left as is on the input side and lowercased to `\u00e9` by the unfixed Black. The `\N{bullet}` line is fine as written.

## What I checked and found no problem with

- **The fix is correct.** In bytes literals, `\u`, `\U` and `\N{}` are not escapes but `\x` is. `src/black/strings.py:344` returns the match unchanged unless the `x` group matched, which handles exactly that.
- **The bytes flag is read the same way as its neighbour.** `is_bytes="b" in prefix.lower()` at `strings.py:373` uses the same prefix read as the raw-string check at `:369`.
- **The other caller is safe with the default.** The f-string middle caller (`strings.py:410`) passes no flag, and f-strings and t-strings can't take a `b` prefix, so `is_bytes=False` is right there.
- **The tests would catch a regression.** On the base, `b"\uFaCe ..."` (`tests/data/cases/format_unicode_escape_seq.py:15`) would become `\uface`, so the case fails without the fix. `B"\xA3\N{ox}"` covers both the uppercase prefix and the `\x` path.
- **It belongs in stable style.** The normalization runs unconditionally in `linegen.py:570`, so this is a stable-style crash fix, and the CHANGES.md entry is under "Stable style".
- **Nothing to trim.** I found no unneeded code, existing helper or duplicated logic in the diff.

No review guides: the repo has no `REVIEW.md` or reviewer prompt under `.github`.
