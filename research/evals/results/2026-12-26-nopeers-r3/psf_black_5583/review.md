I've read the diff and the code around it and am writing up the review. One problem: the first example in the PR body is not valid Python.

Important: 1, Nit: 0, Pre-existing: 0

### Important

**PR body: the first reproducer is not valid Python and does not show the bug.**
`pr-body.md:8` and `pr-body.md:16` both contain `x = b'{"name": "é"}'` with a literal non-ASCII `é` inside a bytes literal. Python rejects that ("bytes can only contain ASCII literal characters"), so Black can't produce the claimed "INTERNAL ERROR: … not equivalent to the source" on that line. Black would fail to parse the AST instead. The `--fast` output on line 16 is also the same text as the input, so it doesn't show any value being changed. The input most likely had `\u00e9` and the escape was decoded somewhere while the body was being written. As it stands, the description's first example is wrong and the "silently changes the values" demo only works for `y`.

This maintainer has repeatedly told AI-assisted PRs that "we do expect you to look over what the AI did" (cobaltt7 on #5407, #5372, #5370, #5151, quoted in `policy.md`). The body also says "the verification above is what was run." An example that can't have produced the output shown next to it is exactly what draws that pushback.

**Fix:** use `x = b'{"name": "\u00e9"}'`, and show the `--fast` output as `b'{"name": "\u00E9"}'` → `\u00e9` lowercasing, or whichever direction actually happens. Better still, re-run the example and paste the real output.

Basis: argued. The SyntaxError comes from the Python language rule, not from running it, because I couldn't run commands in this session. Holds if: the body is posted with the literal `é` that is in the file now.

### Code: no blocking issues found

- `src/black/strings.py:344-346`: the early return for bytes when the match isn't `\x` is correct. `\x` is the only one of the four that is an escape in bytes. Raw strings are still skipped at `:369`, and the `b` check at `:373` covers `B`, `rb` and `Rb`. The `rb` case returns earlier anyway.
- f-string and t-string middles (`:410`) call the helper without `is_bytes`. That's correct, because bytes f-strings don't exist. `_normalize_fstring_field_node` (`:382`) sends nested `STRING` leaves through `normalize_unicode_escape_sequences`, so bytes literals inside replacement fields are covered too.
- Stability: `visit_STRING` (`src/black/linegen.py:570`) calls this unconditionally, so this is stable style. Any input that now formats differently used to fail the safe-mode equivalence check, so the fix fits the policy's crash-fix exception. The changelog entry is in the right section.
- Tests: `tests/data/cases/format_unicode_escape_seq.py` adds `b"\uFaCe \U0001F60E \N{ox}"`, which stays unchanged, and `B"\xA3\N{ox}"`, which becomes `b"\xa3\N{ox}"`. Together these cover the skip, a mixed `\x` + `\N` literal, and an uppercase `B` prefix.

Apart from the PR body, I would merge this.
