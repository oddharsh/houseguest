Important: 1, Nit: 0, Pre-existing: 0

The code change is correct and small. Black lowercases hex in `\u`/`\U` and uppercases `\N{...}` names in every string, and it does this in the stable style (`linegen.py:570`). In a bytes literal those three are plain characters, not escapes, so changing them changes the value. On a bytes literal like the new test line (`b"\uFaCe …"`), Black fails with an AST-equivalence error. The new `is_bytes` guard (`src/black/strings.py:344`) is the smallest fix. The default `False` is needed because the f-string caller at `strings.py:410` doesn't pass it, and f-strings can't be bytes anyway. Uppercase `B` is covered because `prefix.lower()` is used. The test cases cover `\u`, `\U`, `\N{}` and the `\x` that's still normalized, with both `b` and `B` prefixes. The CHANGES entry sits under "Stable style", which is right for a crash fix. I'd merge the code as it is. The one blocker is the PR body.

### Important

**The PR body's reproduction example is broken (`pr-body.md:7-18`)**
- The first example is `x = b'{"name": "é"}'`, with a literal `é` inside a bytes literal. That isn't valid Python: bytes literals can only contain ASCII characters (`SyntaxError: bytes can only contain ASCII literal characters`). So this line can't produce the "INTERNAL ERROR: Black produced code that is not equivalent to the source" shown. Black fails earlier, because it can't parse the source into an AST.
- The `black --fast` output shown for that line is identical to the input, so it doesn't show the "silently changes the values" problem it claims to.
- It looks like the source was `b'{"name": "\u00E9"}'` and the escape got turned into `é` somewhere while the body was being written.
- This matters for this maintainer in particular. cobaltt7 has said (in #5407, #5372, #5370 and #5151) that AI use is allowed only if "you've reviewed the code it writes". This PR openly says it was written with Claude Code. A first example that can't run and output that doesn't match it are exactly what makes a maintainer think nobody checked the result.
- **Fix:** use `b'{"name": "\u00E9"}'` and show the real `--fast` output (`\u00e9`), or just keep the `b"\N{bullet}"` line, which is correct as it is.
