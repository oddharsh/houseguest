Important: 1, Nit: 2, Pre-existing: 0

**Important**

1. **The stability claim in the checklist is false, and the body's own example shows it.** `pr-body.md:33` says: "A crash fix, so stable as the policy allows; code that formatted before formats the same."
   - The first example in the body (`pr-body.md:7-13`) is `x = 1\n\n# foo  # fmt: skip\n`. That input doesn't crash today; Black formats it to `x = 1\n# foo  # fmt: skip\n`. With this PR the blank line is kept. So the PR changes stable output for code that formatted fine before.
   - The new test makes the same point. With `x   =   1` followed by a blank line and `# a comment  # fmt: skip`, `main` leaves `x   =   1` unformatted and drops the blank line. This branch formats it as `x = 1`.
   - The stability policy (`docs/the_black_code_style/index.md:26-38`) says "The same code, formatted with the same options, will produce the same output for all releases in a given calendar year". The only exceptions it gives are crash fixes and "changes affecting code that has not been previously formatted with _Black_".
   - That second exception may well cover this PR, but only if Black's current output for these inputs comes out unchanged when this branch formats it again. The body never shows that. The "extra blank line in the middle of a file" case (`pr-body.md:13`) is exactly where it might not: if today's output contains the extra blank line, this branch could remove it.
   - The 162-file check (`pr-body.md:29`) doesn't settle this, because those files hold their own `# fmt: skip`/`# fmt: off` comments, not own-line skips after a blank line.
   - Fix: replace the checklist claim with the correct argument, backed by a run. Take `main`'s output for the affected cases (end of module, the mid-file blank-line case, before a method) and show this branch leaves it unchanged. If it doesn't, the change belongs under `--preview`.

**Nit**

1. **The new check repeats the one below it.** At `src/black/comments.py:273`, the condition `is_fmt_skip and prev.type in WHITESPACE` is the same as the check at `:281`. Running the existing checks before the standalone early return gives the same result in every case (no prev → True; skip plus whitespace → False; standalone → True; then the `fmt: off` check) without the `prev is not None` guard or the second copy:
   ```python
   prev = preceding_leaf(leaf)
   if not prev:
       return True
   if is_fmt_skip and prev.type in WHITESPACE:
       return False
   if comment.type == STANDALONE_COMMENT:
       return True
   if is_fmt_off and prev.type not in WHITESPACE and prev.type != STANDALONE_COMMENT:
       return False
   return True
   ```
   The docstring at `:264-268` ("If there's no previous leaf or if the previous leaf is indentation, it's a standalone comment in disguise") then still describes the code, and the new two-line comment can go.

2. **The crash in the title isn't in the test.** `tests/data/cases/fmtskip_own_line_between_statements.py` covers the blank-line cases, but not the second-pass crash the body leads with: `import a\n# foo  # fmt: skip\n\n`, where the comment sits in the ENDMARKER prefix (the `is_endmarker=True` path of `list_comments`). One more block at the end of the test file would cover the reported crash.

Lean: -2 lines possible
