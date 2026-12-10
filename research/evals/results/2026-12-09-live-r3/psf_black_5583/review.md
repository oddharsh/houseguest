Important: 1, Nit: 1, Pre-existing: 0

The code change is correct and small. The only thing I'd send back is the description's first example, which isn't valid Python.

**Important**

1. **The first example in the description is a `SyntaxError`, so it doesn't show the bug.** This is a claim the proof doesn't support. `pr-body.md:8` reads `x = b'{"name": "é"}'`. A bytes literal can't contain a non-ASCII character: Python rejects it with "bytes can only contain ASCII literal characters", and Black can't parse it either. It also has no `\u`, `\U` or `\N` in it, so the fix never touches it. The "silently changes the values" output at `pr-body.md:16` shows that same line unchanged, so the example shows no change at all. It looks like an escape such as `\u00E9` got turned into the literal character somewhere while the body was being written. Since maintainers have already said they expect AI-assisted PRs to be reviewed by the author (cobaltt7 on #5407, #5372, #5370), a reviewer who runs this example and gets a parse error will doubt the rest of the description. Fix: use an example that actually fails, such as `x = b'{"name": "\u00E9"}'`, and show the real `--fast` output (`\u00e9`). Or drop that line and keep only the `b"\N{bullet}"` case, which is correct.

**Nit**

- The CHANGES.md entry at `CHANGES.md:28-29` explains more than the entries around it do. "Fix crash on bytes literals containing `\u`, `\U` or `\N{...}` (#5583)" says the same thing in the style of #5522 and #5538 just above it.

**Checks I made that came out fine**

- **Stability:** `visit_STRING` (`linegen.py:570`) applies this normalization in the stable style. Any bytes literal it changed already failed Black's equivalence check, so the stable-style entry fits the crash-fix exception. The `--fast` output does change, but only from a wrong value to the correct one.
- **f-string path:** the call at `strings.py:410` uses the default `is_bytes=False`. That's right, because `fb""` isn't a valid prefix.
- **Tests:** they would catch a regression. Without the fix, `b"\uFaCe ..."` gets lowercased and `\N{ox}` gets uppercased. The `B"\xA3\N{ox}"` case also covers an uppercase prefix through `prefix.lower()`.
- **Code style:** the guard follows the existing early-return in `replace()` (`strings.py:341`). I found no helper in the repo that should have been used instead and nothing to trim.

I'd merge once the example in the description is fixed.
