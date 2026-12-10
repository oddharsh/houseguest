Important: 0, Nit: 2, Pre-existing: 0
No blocking issues

I traced the fix through `list_comments` and `_generate_ignored_nodes_from_fmt_skip`, and it holds up.

**How the bug happens.** A comment gets the `STANDALONE_COMMENT` type when it isn't on the first line of the leaf's prefix, which is what a blank line before it causes. At base, that type hit `return True` before the existing check at `comments.py:281`, which ignores a `# fmt: skip` whose previous leaf is `NEWLINE`/`INDENT`/`DEDENT`.

**What the fix changes.** The new line 273 applies that same check to standalone comments. Only own-line `# fmt: skip` comments between statements are affected:
- Inside brackets the previous leaf is a bracket or a token, so those comments still pass (`fmtskip_in_parens.py`, `fmtskip_after_bracket_with_comment.py`).
- At the start of a file there is no previous leaf, so the result is still True.
- `fmtskip11.py` (`# comment 1  # fmt: skip` after a blank line, below a `def`) has no output section, so it must stay unchanged. Ignoring the comment there can't add a change.

**Tests and changelog.** The new case file fails on base: `x   =   1` followed by a blank line and an own-line skip gets merged and loses the blank line. The test runner's stability pass would catch a regression. The CHANGES.md entry is under "Stable style", which fits a crash fix under the stability policy (`docs/the_black_code_style/index.md:33`). The AI disclosure is there, and no maintainer comment in `policy.md` forbids AI-assisted PRs.

### Nits

1. **`src/black/comments.py:270-273`: the new line repeats the check at line 281.** Line 273 restates `is_fmt_skip and prev.type in WHITESPACE`, plus a `None` guard that line 275 already handles. Letting standalone skips fall through gives the same result for every comment that is only a `# fmt: skip`:
   ```python
   if comment.type == STANDALONE_COMMENT and not is_fmt_skip:
       return True

   prev = preceding_leaf(leaf)
   ```
   With this, the `prev` move and the two-line comment can go: the existing line 281 applies to both comment types, and there's one condition to keep correct instead of two.
   - One known difference: a comment that has both `fmt: off` and `fmt: skip`, placed inside brackets after a non-whitespace leaf, would be rejected by line 279. Base and this PR both accept it.

2. **`tests/data/cases/fmtskip_own_line_between_statements.py`: the crash from the body isn't tested.** The body's main repro is `import a` / `# foo  # fmt: skip` / blank line, which fails with "produced different code on the second pass". In the test file, `import os` is followed by a blank line and `x   =   1`, not by a skip comment.
   - It goes through the same branch, so the existing cases would already catch a regression.
   - Adding `import b` directly followed by `# c  # fmt: skip` would pin down the crash the CHANGES entry names.

I'd merge this as is.

Lean: -2 lines possible
