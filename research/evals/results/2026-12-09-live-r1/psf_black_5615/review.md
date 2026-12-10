Important: 0, Nit: 3, Pre-existing: 0
No blocking issues

I'd merge this once the nits are handled. The fix is a single condition in `_is_valid_standalone_fmt_comment`. The new check copies the one at `src/black/comments.py:281`, which a `# fmt: skip` on its own line after a blank line could never reach because of the early `return True`. Cases inside brackets, where the previous leaf isn't `NEWLINE`/`INDENT`/`DEDENT`, behave exactly as before. The new case file fails on base, as the body says, and keeps working as a regression test. The AI use is disclosed, which fits the maintainers' stated position (#5407, #5372: AI is allowed if you review what it wrote). No `REVIEW.md` or reviewer prompt exists in the repo.

**Nits**

1. **The new branch could reuse the existing check instead of repeating it.** `comments.py:270-273` adds `not (is_fmt_skip and prev is not None and prev.type in WHITESPACE)`, which is the check at `:281` plus a `None` guard that `:275` already does. A shorter version with the same intent:
   ```python
   if comment.type == STANDALONE_COMMENT and not is_fmt_skip:
       return True
   prev = preceding_leaf(leaf)
   ```
   With that, standalone `# fmt: skip` comments fall through to the checks at `:275` and `:281`. It also leaves `prev = preceding_leaf(leaf)` where it was, and it gets rid of a three-part negated condition, which takes longer to read than the branches below it. One difference: a single comment that has both `fmt: off` and `fmt: skip` would also reach the `is_fmt_off` check at `:279`. If that matters, keep the PR's form.

2. **The test doesn't include the crash the title and changelog lead with.** The body's crash input is `import a\n# foo  # fmt: skip\n\n`. In `tests/data/cases/fmtskip_own_line_between_statements.py`, the import is followed by a blank line and `x   =   1`, so the case where the first pass inserts the blank line after an import never runs. Adding `import a` directly followed by `# foo  # fmt: skip` (at the end of the file or before a statement) would pin the "produced different code on the second pass" crash that the CHANGES entry describes.

3. **The stability line in the body overstates what was checked.** The checklist says "code that formatted before formats the same". The body's own example contradicts that: `x = 1\n\n# foo  # fmt: skip` used to lose its blank line and now keeps it. The rule in `docs/contributing/the_basics.md:73-74` is narrower: "Exceptions are fixing crashes or changes that would not affect an already-formatted file." The 162-file comparison checks source → output on base and on the branch. It doesn't check that base's *output* stays unchanged on the branch, and that's what the rule asks about. Reword the line to match the rule, and either run the branch over base-formatted output or say that check wasn't done.

Lean: -1 line possible
