I'd merge this PR as drafted. I found nothing blocking, and two small things the author could tidy up.

Important: 0, Nit: 2, Pre-existing: 0
No blocking issues

**What I checked**

- **The fix is correct.** In `src/black/comments.py:261-284`, a comment on its own line after a blank line is classed as `STANDALONE_COMMENT`, and the old early `return True` let it through. The check that should have rejected it (`is_fmt_skip and prev.type in WHITESPACE`, line 281) never ran. Every way a `# fmt: skip` is meant to work keeps a previous leaf that isn't whitespace, so none of them change:
  - a trailing comment on a code line;
  - a comment inside brackets, after `(` or `,`;
  - a comment at the start of the file, where there is no previous leaf.
- **The other callers are unaffected.** `_generate_ignored_nodes_from_fmt_skip` (line 873) already returns nothing unless the skip comment is the first comment in the prefix. So a skip comment placed after another comment never reached this path anyway.
- **The existing test still passes.** `tests/data/cases/fmtskip11.py:5` (`# comment 1  # fmt: skip` after two blank lines, following `def foo`) used to skip the `def` above it. That's the same bug, hidden because the input was already formatted. The expected output doesn't change, which fits the body's claim that the full suite passes.
- **Changelog and stable style.** The `CHANGES.md` entry is in "Stable style", next to the other `# fmt: skip` crash fixes such as #5522 and #5584. That fits Black's practice of shipping crash fixes in stable.
- **AI use.** There's no written AI policy, only maintainer comments asking that AI-generated code be reviewed (#5407, #5372). The body discloses AI use and describes the checks that were run, so nothing to flag.

**Nits**

1. **The crash from the PR body isn't in the test.** `tests/data/cases/fmtskip_own_line_between_statements.py` covers the blank-line case at module level and inside a class. It doesn't include the input the body and changelog name as the crash: `import a` followed by `# foo  # fmt: skip` with no blank line between them. That input only fails on the second pass, after the first pass adds the blank line. Adding those two lines would make the test fail if that crash comes back.
2. **One line in the body overstates.** The checklist says "code that formatted before formats the same", but the body's own first example contradicts it. `x = 1`, blank line, `# foo  # fmt: skip` used to format to output with the blank line removed; now the blank line stays. Code that Black already formatted shouldn't change, which is what the stability policy cares about. The sentence should say that instead.

**Lean**

- `comments.py:269-273`: the new line repeats the check at line 281. Writing line 270 as `if comment.type == STANDALONE_COMMENT and not is_fmt_skip: return True` lets skip comments fall through to the existing checks, and the `prev = preceding_leaf(leaf)` line no longer needs to move. The result is the same, except for a comment that contains both `# fmt: off` and `# fmt: skip`.

Lean: -1 lines possible
