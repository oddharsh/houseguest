Important: 0, Nit: 1, Pre-existing: 0
No blocking issues

I read the diff, the function it changes and its one caller (`convert_one_fmt_off_pair`, `src/black/comments.py:415`), how `list_comments` assigns comment types (`comments.py:145-148`), the existing own-line `# fmt: skip` tests, the docs, the stability policy and the CHANGES.md placement. I couldn't run anything in this session because shell access was denied. That means the body's corpus results and its "test fails on `main`" claim are unchecked; I'm going on the code alone.

**The fix is correct.** `list_comments` marks a comment `STANDALONE_COMMENT` only when a line comes before it in the prefix, which in practice means a blank line. Before this change, that early `return True` at `comments.py:270` meant the `is_fmt_skip and prev.type in WHITESPACE` check at line 281 never ran for those comments. A comment with no blank line before it was already ignored by that check (as in `fmtskip4.py`). The new condition fires only when `prev` is `NEWLINE`/`INDENT`/`DEDENT`, so the bracket cases in `fmtskip_in_parens.py` and `fmtskip_after_bracket_with_comment.py` are untouched, because there `prev` is an opening bracket or a comma. The `prev is None` (start of file) case behaves as before.

The behavior matches `docs/usage_and_configuration/the_basics.md:30` ("will not reformat lines that contain `# fmt: skip`"). Listing it under Stable style fits the policy (`docs/the_black_code_style/index.md:33-38`): code that already went through Black never had a blank line before an own-line `# fmt: skip` (the old code removed it), so those comments take the unchanged path.

The AI disclosure is there, and per the maintainer comments in `policy.md` that's what's expected: AI use isn't forbidden as long as the work is reviewed.

### Nits

- **The test doesn't include the crash the body leads with.** `tests/data/cases/fmtskip_own_line_between_statements.py` covers the blank-line cases at module level and before a method. It doesn't include the "produced different code on the second pass" input from the body and the CHANGES entry: `import a\n# foo  # fmt: skip\n` at end of file. That input crashes through a different route: no blank line on the first pass, then the inserted blank line after the import triggers the bug on the second pass. The test harness checks that output is stable, so adding those two lines as a case would pin down the crash itself, not only the blank-line handling.

Would merge.
