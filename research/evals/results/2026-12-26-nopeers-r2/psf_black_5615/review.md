Important: 0, Nit: 0, Pre-existing: 0
No blocking issues

I couldn't run anything: Bash was denied in this session. So I checked the fix only by reading the code, and none of the body's run claims are confirmed. Those are: the new case failing on `main`, the full test suite passing, and the 162-file corpus giving identical output.

**What I checked**

- **The body's root cause is correct.** In `src/black/comments.py:145-148`, a comment only gets the `COMMENT` type when it's the first line of the prefix (`index == ignored_lines and not is_endmarker`). Otherwise it becomes `STANDALONE_COMMENT`.
  - A `# fmt: skip` directly under a statement is therefore a `COMMENT`. It reaches the old `is_fmt_skip and prev.type in WHITESPACE` check (`comments.py:281`) and is ignored.
  - After a blank line it's `STANDALONE_COMMENT`, and before this PR it hit the early `return True`.
  - The new line 273 applies the same rule to that branch, so the two paths now agree.
- **`# fmt: off` behaves as before.** The new condition only rejects when `is_fmt_skip` is set.
- **Inside brackets, nothing changes.** There `prev` is a bracket or a comma, not `WHITESPACE`, so the result is the same as before.
- **The `prev is None` case still returns `True`**, as it did before. Moving `preceding_leaf` above the branch only computes it once more per standalone fmt comment.
- **Existing tests should still hold.** `tests/data/cases/fmtskip11.py:1-6` has `def foo(): pass`, two blank lines, then `# comment 1  # fmt: skip`, and it's an identity case. The `def` is already formatted, so skipping it (old) and formatting it (new) give the same output.
- **Stability policy.** `docs/the_black_code_style/index.md:33-38` allows crash fixes in stable. The changelog's "Stable style" section already has many fixes of this kind (#5522, #5538, #5584, #5588, #5586). The entry is in the right section and uses the PR number.
  - Old Black's output for this case wasn't a fixed point (the blank line was removed or added), so code it had already formatted shouldn't change.
  - I couldn't settle by reading whether old Black had a stable output when the skipped statement above was a compound block, like an unformatted `def` body followed by blank lines and `# fmt: skip`. This is the one thing worth running: format that input with `base` twice. If the output is stable and HEAD changes it, it's a stable-style change.
- **Test and docs.** The new case covers module level after a blank line, before a `class`, and a misindented own-line skip before a method. That matches the neighboring `fmtskip*.py` cases. The docs (`docs/usage_and_configuration/the_basics.md:30`) already say `# fmt: skip` applies to "lines that contain" it, which the fix now follows.
- **AI policy.** There's no written rule. The maintainer's comments (#5372, #5407) expect AI-written PRs to be reviewed and up to standard. The body discloses AI use, and the diff is small and focused.

**Lean:** the code change is three lines on the shared check. It reuses `WHITESPACE` and `preceding_leaf` and adds no helper, so there's nothing to trim.

I would merge, assuming the test suite passes when run.
