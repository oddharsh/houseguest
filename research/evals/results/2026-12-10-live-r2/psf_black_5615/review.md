Important: 1, Nit: 2, Pre-existing: 0

The fix is small and goes in the right place: `_is_valid_standalone_fmt_comment` returned early for `STANDALONE_COMMENT` before its own `is_fmt_skip and prev.type in WHITESPACE` check could run. The body's claim about `fmtskip4.py` matches the file. AI use is disclosed, and no written AI rule exists to break. I couldn't run Black here, so the stability question below is reasoned from the code, not tested.

### Important

**1. A change to stable style with no evidence it's limited to crashing or unstable input** (`src/black/comments.py:270-273`, CHANGES.md entry under "Stable style")

- **The rule.** `docs/the_black_code_style/index.md`, Stability Policy: "If code has been formatted with _Black_, it will remain unchanged when formatted with the same options using any other release in the same calendar year … We may still fix bugs where _Black_ crashes on some code".
- **What changes.** Every own-line `# fmt: skip` that sits after a blank line, between statements, now skips nothing. Before, it left the statement above it unformatted. The PR's own test shows the difference: `x   =   1` followed by a blank line and `# a comment  # fmt: skip` is now rewritten to `x = 1` (`tests/data/cases/fmtskip_own_line_between_statements.py:5-7` → `:25-27`).
- **Where the body's proof falls short.** The checklist says "code that formatted before formats the same", but nothing shown supports it:
  - The body itself says that in the middle of a file the old code "an extra blank line can appear instead". That is a case that settles, not one that crashes.
  - Once the blank-line limit is reached (two at module level, one before a method), the old output is a fixed point: an unformatted statement, blank lines, then `# fmt: skip`. That is code "formatted with Black", and this PR now changes it.
  - The 162-file corpus comparison only covered files that already had `fmt:` directives. The body doesn't say any of them contain this pattern.
- **Possible fixes:**
  - Put the behavior change behind preview and keep only the EOF/`import` crash fix in stable.
  - Or show that every old output of this shape is unstable. For example, run old Black twice on `x   =   1\n\n\n# fmt: skip\ny = 2` and on the class/method case in the test, and paste the results.
- Holds if: old Black reaches a fixed point on at least one input where a blank line comes before an own-line `# fmt: skip` (for example, after the second pass in the mid-file case the body describes).

### Nit

**1. The same check now appears twice** (`comments.py:273` and `:281`). Both lines test `is_fmt_skip and prev.type in WHITESPACE`. Move that one check above the `STANDALONE_COMMENT` early return and keep `return True` there. That deletes the new compound `not (… and … and …)` and the comment explaining it, and leaves one check that both branches share:
```python
prev = preceding_leaf(leaf)
if is_fmt_skip and prev is not None and prev.type in WHITESPACE:
    return False
if comment.type == STANDALONE_COMMENT:
    return True
```
The docstring ("standalone comment in disguise") then still reads correctly.

**2. The crash the PR headlines isn't tested.** The body leads with `import a` / `# foo  # fmt: skip` / blank line at end of file, which crashes with "produced different code on the second pass". The new test case has a blank line before every own-line `# fmt: skip`, and none of them is at end of file, so it never runs the case where the first pass inserts the blank line. Adding the three-line reproduction from the body as its own case file would cover it.

Lean: -2 lines possible
