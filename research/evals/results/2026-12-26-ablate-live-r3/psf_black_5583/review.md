Important: 1, Nit: 0, Pre-existing: 0

**Important**

*The PR body's reproduction is wrong*

1. `pr-body.md:8` and `pr-body.md:16`: the first example, `x = b'{"name": "é"}'   # JSON stored as bytes`, is not valid Python. A bytes literal can only hold ASCII characters, so CPython rejects it with `SyntaxError: bytes can only contain ASCII literal characters`. Black would fail on it with a parse or AST error, not the "not equivalent to the source" error the body shows. The `--fast` output at line 16 is also the same as the input, so it doesn't show the "silently changes the values" it's meant to show. It looks like an escape such as `\u00E9` got turned into `é` somewhere between the test run and the body. The fix is to show the real input, e.g. `x = b'{"name": "\u00E9"}'`, and its `--fast` output `b'{"name": "\u00e9"}'`.
   - This holds the merge because of how this maintainer treats AI-written PRs. The PR discloses Claude Code. On #5372, #5370 and #5151 (quoted in `policy.md`), cobaltt7 wrote: "we do expect you to look over what the AI did, that you've reviewed the code it writes". They closed those PRs. A headline repro that doesn't reproduce is exactly the sign they cite. The `b"\N{bullet}"` example is fine.
   - Basis: argued. I couldn't run the snippet because Bash was denied, so the step "CPython rejects non-ASCII in bytes literals" comes from the language reference, not from output.

**Code**

I found nothing that would block the code.
- **The guard is in the right place.** In `src/black/strings.py:344-346` the `is_bytes` check runs after the odd-backslash check, so `\\u` handling doesn't change. `\x` is still normalized, which keeps the same bytes value.
- **Prefix handling is right.** `"b" in prefix.lower()` (`strings.py:373`) covers `b`, `B` and `Rb`-style prefixes. Raw prefixes return early at line 369 anyway.
- **The other paths can't see bytes.** The f-string path (`strings.py:410`) calls with the default `is_bytes=False`, which is correct because f-strings and t-strings can't be bytes. `_normalize_fstring_field_node` (`strings.py:382`) routes nested `STRING` leaves through `normalize_unicode_escape_sequences`, so bytes inside a replacement field also get the guard.
- **The CHANGES entry belongs under Stable style.** `visit_STRING` (`linegen.py:570`) calls the normalization with no preview gate, and the fix only changes output that used to crash or change values.
- **The tests cover it.** `format_unicode_escape_seq.py:15-16` checks lowercase `b` and uppercase `B`, all three escape kinds, and `\x` being lowercased next to `\N{ox}` being left alone.

I wouldn't merge with the body as it is; once the reproduction is fixed I would.
