Important: 1, Nit: 0, Pre-existing: 0

The code change is correct and as small as it can be. I'd merge it once the description's first example is fixed.

### Important

**The PR body's lead example isn't valid Python, so it can't reproduce the crash it describes.**

`pr-body.md:8` and `:16` show:

```python
x = b'{"name": "é"}'   # JSON stored as bytes
```

I grepped the file, and that is a literal `é` (U+00E9), not a `\u00e9` escape. Python allows only ASCII characters in bytes literals, so this line raises `SyntaxError: bytes can only contain ASCII literal characters`. Black would fail to parse the file. It would not print the "INTERNAL ERROR: Black produced code that is not equivalent to the source" shown in the body.

The `--fast` output also shows `x = b'{"name": "é"}'` unchanged. That contradicts the claim that `--fast` "silently changes the values". It looks like the source originally said `b'{"name": "\u00E9"}'` and the escape was rendered into the character somewhere along the way.

This matters here because the PR says it was written with Claude Code. cobaltt7 has said on #5407, #5372, #5370 and #5151 that they expect contributors to have "look[ed] over what the AI did". A reproduction that cannot produce the stated error is the kind of thing that draws that pushback, and the maintainer would ask for it to be fixed before reviewing further.

**Fix:** write the example as `x = b'{"name": "\u00E9"}'`. Show the `--fast` output as the unchanged `\u00E9` on base, or as the lowercased `\u00e9` it actually produces. The `y = b"\N{bullet}"` line is fine.

Basis: argued. I read the literal `é` at `pr-body.md:8` myself. The inferred step is that Python rejects it: that comes from the language rule, because I couldn't run Python in this session.

### What I checked

- **The fix itself.** `src/black/strings.py:344` adds a check: in bytes, anything other than `\x` is now returned unchanged. That's correct, because in bytes literals `\u`, `\U` and `\N{}` are plain characters, while `\x` is a real escape. Raw strings already return early at `strings.py:369`, so `rb`/`br` never reach the new check.
- **Other callers.**
  - The f-string middle path at `strings.py:410` leaves `is_bytes` at its default. That's fine, because an f-string can't have a `b` prefix.
  - Bytes literals nested inside f-string replacement fields go through `normalize_unicode_escape_sequences` (`strings.py:382`), so the fix covers them too.
  - The only other caller is `linegen.py:570`, which also goes through `normalize_unicode_escape_sequences`.
- **Stable vs. preview.** The normalization runs unconditionally in stable (`linegen.py:570`). A crash fix there is allowed under the stability policy, and the changelog entry is in the "Stable style" section.
- **Tests.** The cases at `format_unicode_escape_seq.py:15-16` cover `\u`, `\U` and `\N{}` in bytes, and the uppercase `B` prefix mixed with `\x`. They sit next to the existing `b"\x1F..."` case.

### Lean

Nothing to trim: the change is a 3-line guard plus one keyword argument.
