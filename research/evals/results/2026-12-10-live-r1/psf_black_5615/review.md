Important: 0, Nit: 3, Pre-existing: 0
No blocking issues

I'd merge this once the test nit is addressed. The fix is a one-condition change in the only caller path (`convert_one_fmt_off_pair` at `src/black/comments.py:415`). The explanation of the bug matches the code: `list_comments` (`comments.py:145-148`) marks a comment as `STANDALONE_COMMENT` only when it isn't on the first line of the prefix. That means a blank line before it, or the comment sitting in the `ENDMARKER` prefix. Those comments returned `True` before reaching the `is_fmt_skip and prev.type in WHITESPACE` check at line 281. The bracket cases (`prev` is `(`, `[` or `,`) still return `True`, and the existing `fmtskip_in_parens.py` and `fmtskip_after_bracket_with_comment.py` tests cover them. AI use is disclosed. The maintainer comments listed in policy.md (#5407, #5372) ask that the contributor review the AI's output, and nothing in this diff suggests they didn't. No other path in `src/black` acts on an own-line `# fmt: skip` this way (`ranges.py:477` only checks the text of an existing `STANDALONE_COMMENT`), so the missing-check pass found nothing.

### Nits

1. **The headline crash isn't in the test.** The title and CHANGES entry are about the "produced different code on the second pass" crash after an import (`import a\n# foo  # fmt: skip\n` at end of file). `tests/data/cases/fmtskip_own_line_between_statements.py` only covers inputs that already have the blank line, and none of its cases has the comment as the last thing in the file. The harness's second-pass check would catch a regression of that exact input, so add it to the test file; it costs three lines.

2. **The compound return at `comments.py:273` repeats line 281.** `return not (is_fmt_skip and prev is not None and prev.type in WHITESPACE)` restates the `not prev` / `is_fmt_skip and prev.type in WHITESPACE` checks just below it. This version is shorter and just as readable:
   ```python
   if comment.type == STANDALONE_COMMENT and not is_fmt_skip:
       return True
   prev = preceding_leaf(leaf)
   ```
   Let `# fmt: skip` fall through to the existing checks. It also avoids calling `preceding_leaf` for every standalone `# fmt: off`, which the current diff now does. One difference: a comment containing both `# fmt: off` and `# fmt: skip` would also hit the line-279 `fmt: off` check. Don't worry about that case. Keep the two-line comment on the `if`.

3. **One checklist claim is wrong.** The body says "code that formatted before formats the same", but its own first example (`x = 1\n\n# foo  # fmt: skip`) used to format without error and now gives different output. The stability policy is about output *Black* already produced. That output (`x = 1\n# foo  # fmt: skip`, no blank line) does stay the same, because that comment was never standalone. Say that instead.

Lean: -2 lines possible
