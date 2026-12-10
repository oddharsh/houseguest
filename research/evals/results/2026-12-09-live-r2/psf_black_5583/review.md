Important: 1, Nit: 0, Pre-existing: 0

The code is correct and small, and I'd merge it once the description is fixed.

**Important**

1. **The description's first example is not valid Python, so the bug report it supports doesn't reproduce.** See `pr-body.md:8` and `pr-body.md:16`. The repro is `x = b'{"name": "é"}'`, and a bytes literal can only contain ASCII characters. Running Black on the example gives a parse error ("Cannot parse"), not the "INTERNAL ERROR … not equivalent" message the body quotes. The `--fast` output on line 16 also shows `x` unchanged, which contradicts "silently changes the values." The `\u` escape most likely got decoded to `é` somewhere while the body was being written. Something like `b'{"name": "\u00E9"}'` would show the bug, with `--fast` lowercasing it to `\u00e9`. A maintainer who pastes this example into Black won't see the crash, and on a PR marked as AI-written (`pr-body.md:33`) that alone gets it questioned. The maintainers' stated expectation (#5407/#5372, cobaltt7) is that "you've reviewed the code it writes." Fix: change both lines to an escaped example and paste the real output from running it. The `y = b"\N{bullet}"` line is correct.

Checked and fine:
- **Escape handling** (`strings.py:344`, `is_bytes and not groups["x"]`): only `\x` is an escape in bytes. `\u`, `\U` and `\N{}` are plain characters there.
- **Prefixes:** raw prefixes (`rb`, `Rb`, …) already return early at line 369. `B"…"` is handled by `prefix.lower()`, and the test covers that case.
- **The `is_bytes=False` default:** the f-string caller at `strings.py:410` can't be bytes, so the default is correct there and needs no extra argument.
- **Stable style:** escape normalization is applied unconditionally in `linegen.py:570`, so this fix belongs under "Stable style" in CHANGES.md, which is where the entry is. The only inputs whose output changes are ones that used to crash (or, under `--fast`, have their values corrupted), which is in line with the stability policy.
- **Tests:** the new cases in `format_unicode_escape_seq.py:15-16` would fail on `base` because of the AST-equivalence check, so they catch a regression.
- **Duplicates:** I found no earlier changelog entry for this. #4003 was a different bytes crash, about strings that look like docstrings.
