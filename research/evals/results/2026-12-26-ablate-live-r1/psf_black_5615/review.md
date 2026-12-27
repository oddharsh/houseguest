Important: 0, Nit: 2, Pre-existing: 0
No blocking issues

I wasn't allowed to run anything in this session, so every finding below comes from reading the code. I didn't reproduce the bug on `base` or run the new test case.

**What I checked**

- **Root cause.** At `base`, `_is_valid_standalone_fmt_comment` returned `True` for any `STANDALONE_COMMENT` before it reached the `is_fmt_skip and prev.type in WHITESPACE` check (`src/black/comments.py:281`). That matches the body's explanation, and the fix sends own-line `# fmt: skip` comments through that check too.
- **Other callers and paths.** The only caller is `convert_one_fmt_off_pair` (`comments.py:415`). A comment that has both `# fmt: off` and `# fmt: skip` gets the skip handling anyway (`generate_ignored_nodes`, `comments.py:682`), so making such a comment invalid after a blank line doesn't silently switch off a `# fmt: off` region. Plain `# fmt: off` is unchanged.
- **Inside brackets.** The previous leaf there is an opening bracket or a token, never NEWLINE/INDENT/DEDENT, so the existing tests `fmtskip_in_parens.py` and `fmtskip_after_bracket_with_comment.py` keep their behaviour.
- **Changelog.** The CHANGES.md entry is under "Stable style" with the PR number. That fits the stability policy's crash-fix exception (`docs/the_black_code_style/index.md:33`).
- **AI disclosure.** It's present, and the body describes what was checked. That's what the maintainer (cobaltt7) asked for in #5372 and #5407.

### Nits

1. **The headline crash input isn't in the test.** The body's main reason for the PR is the second-pass crash on `import a` / `# foo  # fmt: skip` / blank line. But the new test `tests/data/cases/fmtskip_own_line_between_statements.py:1-17` has `import os` followed by a blank line and `x = 1`, so the comment never comes right after an import. Adding the body's three-line case would pin the crash it fixes. Basis: read

2. **Simpler fix: don't repeat the condition** (`src/black/comments.py:269-273`). The new early return copies the check that already sits a few lines below (`comments.py:281`). This gives the same result:
   ```python
   if comment.type == STANDALONE_COMMENT and not is_fmt_skip:
       return True

   prev = preceding_leaf(leaf)
   ```
   An own-line `# fmt: skip` would then reach the existing `if not prev` and `is_fmt_skip and prev.type in WHITESPACE` checks. It also avoids calling `preceding_leaf` for every standalone `# fmt: off`. The two versions differ only for a comment holding both `# fmt: off` and `# fmt: skip` inside brackets, which is unusual. Basis: read

Neither nit would hold the merge, so I would merge this.

Lean: -2 lines possible
