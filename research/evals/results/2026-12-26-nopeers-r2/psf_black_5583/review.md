Important: 1, Nit: 0, Pre-existing: 0

**The code change is correct, and I'd merge it once the PR body is fixed.** The fix itself (`src/black/strings.py:344-346`, `:372-374`) is right. In bytes literals only `\x` is an escape, and `\u`, `\U` and `\N{}` are plain characters. The new guard skips those three only when the prefix has `b`, and still lowercases `\x`. Raw literals still return early at `:369`. The f-string caller at `:410` keeps the default `is_bytes=False`, which is right because f-strings can't be bytes. The test cases at `tests/data/cases/format_unicode_escape_seq.py:15-16` and `:36-37` cover `\u`, `\U` and `\N{}` in bytes, plus `\x` mixed with `\N{}` under an uppercase `B` prefix. The CHANGES.md entry is in the right section. The style doc (`docs/the_black_code_style/current_style.md:254-257`) talks only about string escapes like `"\uabcd"`, so it doesn't need an update. Shipping this as stable is fine under the stability policy: it's a crash fix, and nothing that formatted before formats differently.

### Important

**1. The main example in the PR body isn't valid Python, and the output shown for it can't happen** (`pr-body.md`, lines 8 and 16)

The body's main reproduction is:
```python
x = b'{"name": "é"}'   # JSON stored as bytes
```
- A bytes literal can't contain a non-ASCII character like `é`. CPython rejects this line with `SyntaxError: bytes can only contain ASCII literal characters`. So Black can't produce the "not equivalent to the source" error shown; it can't even parse the file as Python.
- The `--fast` output on line 16 is the same text as the input, `x = b'{"name": "é"}'`. That contradicts the body's own words, "silently changes the values".

The author probably wrote something like `b'{"name": "\u00E9"}'` and the escape was rendered into `é` along the way. Either way, the repro was clearly never checked against its own output.

This matters because of how this maintainer handles AI-written PRs. cobaltt7 has commented on #5407, #5372, #5370 and #5151: "we do expect you to look over what the AI did". The body discloses Claude Code and says "the verification above is what was run". A repro that can't run is exactly what gets such a PR sent back or closed.

**Fix:** replace the example with real escapes, such as `b'{"name": "\u00E9"}'`. Show the actual `--fast` output (`\u00e9`) and the real error from running it.

Basis: argued. Every line I cite is in the file. The one step I couldn't check here is that CPython raises that `SyntaxError`, because I wasn't allowed to run Python in this review. It's standard documented language behaviour.

Lean: none. The diff is already the minimum: one guard, one keyword argument, two test lines and a changelog entry.
