Important: 0, Nit: 2, Pre-existing: 0
No blocking issues

I couldn't run anything: Bash was denied in this session. So this review comes from reading the code. I did not run the new test or the body's corpus comparison. The test file and the corpus numbers are the PR's own claims.

The fix looks right. In `_is_valid_standalone_fmt_comment` (`src/black/comments.py:269-273`), the early `return True` for `STANDALONE_COMMENT` used to skip the check below it, `is_fmt_skip and prev.type in WHITESPACE` → `False` at line 281. A `# fmt: skip` that sat on its own line after a blank line was therefore applied to the statement above. The new line applies that same check before the early return, so both comment types now behave the same way.

- **Inside brackets:** the previous leaf is a bracket or another token, so nothing changes there. Existing tests already cover this (`fmtskip_in_parens.py`, `fmtskip_after_bracket_with_comment.py`).
- **Top of file** (`prev is None`): unchanged.
- **Stability policy:** the CHANGES entry sits under "Stable style". `docs/the_black_code_style/index.md:33` allows crash fixes there. Old output on these inputs was usually not a fixed point: the skipped statement was left unformatted and then got formatted on the next pass. So output that old Black had already settled on mostly doesn't change, and the body's 162-file byte-identical check supports that.
- **AI disclosure:** it's in the body, and the body explains why the fix works and what was checked, which is what cobaltt7 asked for in #5407 and #5372.

### Nits

1. **The crash from the body has no test.** `tests/data/cases/fmtskip_own_line_between_statements.py` covers the lost or extra blank line (module level, and before a method). It does not include the case the body leads with: `import a` directly followed by `# foo  # fmt: skip`, which crashed with "produced different code on the second pass". The case-file harness already checks that output is stable, so adding that pair (`import a` + `# foo  # fmt: skip`) to the test file would catch the crash if it came back. Today it is only covered indirectly.

2. **Lean: the change could be one line** (`src/black/comments.py:269-273`). The code below the early return already handles `# fmt: skip` correctly. So instead of moving `prev = preceding_leaf(leaf)` up and adding a two-line comment and a new condition, the early return could become:
   ```python
   if comment.type == STANDALONE_COMMENT and not is_fmt_skip:
       return True
   ```
   and the fall-through would give the same result. The only difference is a comment containing both `fmt: off` and `fmt: skip` with a non-whitespace previous leaf: there the fall-through would return `False` where the PR returns `True`. That's an edge case nobody writes, but the author should say which result they want before swapping.

Lean: -3 lines possible

I would merge this. Both nits are optional.
