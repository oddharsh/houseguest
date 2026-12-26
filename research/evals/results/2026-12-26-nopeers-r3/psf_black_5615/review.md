Important: 0, Nit: 3, Pre-existing: 0
No blocking issues

I couldn't run anything here because Bash commands that would execute Python or Black were denied. Everything below comes from reading the code, so no finding has a `run` basis, and I didn't confirm the body's "full suite passes" claim.

The fix is in the right place. At `src/black/comments.py:270-273` (old), an own-line comment (`STANDALONE_COMMENT`) returned `True` before the `is_fmt_skip and prev.type in WHITESPACE` check at `:281` could run. That check is what makes `fmtskip4.py` leave an own-line `# fmt: skip` doing nothing. Now that check also covers own-line comments, and the cases inside brackets keep working, because there `prev` is a bracket or another token rather than `NEWLINE`/`INDENT`/`DEDENT`. The AI disclosure matches what cobaltt7 has asked for (#5372, #5407). I would merge after the test nit.

### Nits

**1. The new test leaves out the crash the PR is about, and its first case probably doesn't hit the bug.** `tests/data/cases/fmtskip_own_line_between_statements.py:5-8`, the case `x   =   1` / blank line / `# a comment  # fmt: skip` / `y   =   [1,2]`:
- The comment sits in the prefix of the `y` NAME leaf.
- On `base`, `_generate_ignored_nodes_from_fmt_skip` (`comments.py:867-877`) looks for something before that leaf. `leaf.prev_sibling` is `None` because `y` is the first child of `expr_stmt`. It then tries `parent.prev_sibling`, which is also `None` because `expr_stmt` is the first child of `simple_stmt`. The comment is `STANDALONE_COMMENT`, so the fallback at `:879` doesn't run.
- So nothing gets skipped on `base` either. Only the cases before `class A:` (`:10-11`) and before `def g` (`:15-16`) reach the bug, because there `prev_sibling` is the statement above.

The case the body leads with is `import a` / `# foo  # fmt: skip` / blank line at end of file. It goes through the ENDMARKER, whose `prev_sibling` is the import, and it isn't in the test. Black's case runner checks that a second pass gives the same output, so adding that input would pin the crash itself. Moving case 1 to the end of the file would also make it hit the bug.
Basis: argued. I traced `:867-902` by reading and didn't run case 1 on `base`.

**2. The checklist's stability claim isn't shown.** The checklist says "code that formatted before formats the same."

The policy at `docs/the_black_code_style/index.md:29-30`: "If code has been formatted with _Black_, it will remain unchanged when formatted with the same options using any other release in the same calendar year."

A counterexample seems possible:
- Old Black skips the statement above an own-line `# fmt: skip` when the next statement is a `class` or `def` (case 2 of the test).
- So a file old Black already formatted can contain an unformatted `y   =   [1,2]`, then two blank lines, then `# fmt: skip`, then `class A:`. Old Black leaves it as is.
- This branch rewrites it to `y = [1, 2]`.

The comparison of 162 corpus files is good evidence that real code doesn't hit this. But the claim should either be narrowed (for example, "only changes code where an own-line `# fmt: skip` sits after a blank line") or be backed by running old Black's output through the branch. The repo's changelog already lists comparable `fmt:` fixes under Stable (#5585, #5549), so I wouldn't ask for this to move to preview.
Holds if: old Black's output for that input keeps the line above unformatted and is stable on a second pass.
Basis: argued. I couldn't run old Black's second pass.

**3. Lean: the fix could be a one-line change to the existing condition.** `src/black/comments.py:269-274`: instead of moving `prev = preceding_leaf(leaf)` up and adding a two-line comment plus a compound return, write:
```python
if comment.type == STANDALONE_COMMENT and not is_fmt_skip:
    return True
```
That lets an own-line `# fmt: skip` fall through to the existing `if not prev` and `if is_fmt_skip and prev.type in WHITESPACE` checks at `:275-282`. The result is the same for every `# fmt: skip` comment except one that holds both `# fmt: off` and `# fmt: skip`. It reuses the check that already exists instead of writing it a second time.
Basis: read (`comments.py:269-284`).

Lean: -2 lines possible
