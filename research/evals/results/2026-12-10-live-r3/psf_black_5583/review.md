Important: 1, Nit: 0, Pre-existing: 0

The code change is small and correct, and I'd merge it once the description is fixed.

- **Placement:** the guard at `src/black/strings.py:344` only runs on the plain `STRING` path (`normalize_unicode_escape_sequences`, line 372), which is the only place a `b` prefix can reach.
- **f-strings:** the f-string caller at `strings.py:410` keeps the old default `is_bytes=False`. That's right, because Python has no bytes f-strings or t-strings.
- **Test:** the new lines in `tests/data/cases/format_unicode_escape_seq.py:15-16,36-37` would catch a regression. Without the guard, `b"\uFaCe"` becomes `b"\uface"` and `B"\xA3\N{ox}"` becomes `b"\xa3\N{OX}"`, and both differ from the expected output.
- **Changelog and style:** the entry is under "Stable style", the right section for a crash fix. The file has no `# flags:` line, so the normalization is already stable (it was promoted in #5526), and nothing here needs gating behind preview.

### Important

**1. The reproducer in the PR body doesn't reproduce what it claims** (`pr-body.md:7-18`)

- **Line 8 is not valid Python.** `x = b'{"name": "é"}'` has a literal non-ASCII `é` inside a bytes literal, which raises `SyntaxError: bytes can only contain ASCII literal characters`. Black reports it as "cannot parse", not as "INTERNAL ERROR: Black produced code that is not equivalent to the source".
- **The `--fast` output contradicts the claim beside it.** It says Black "silently changes the values", yet the `x` line it shows is identical to the input.
- **Likely cause:** the source probably had `\u00E9` and it got decoded to `é` somewhere between running the example and pasting it. As written, a maintainer who copies the example sees a different error than the one described. With this repo's maintainers already flagging AI-generated PRs that weren't reviewed (#5407, #5372, #5151 in `policy.md`), that's the kind of thing that gets a PR closed.
- **Fix:** replace line 8 with something that actually triggers the bug, e.g. `x = b'{"name": "\u00E9"}'`. Then paste the real `black` and `black --fast` output for both lines, so the `--fast` block shows `\u00e9` and `\N{BULLET}`.

Holds if: the uploaded body contains a literal `é` rather than `\u00E9`. I read the drafted `pr-body.md`, which does.
