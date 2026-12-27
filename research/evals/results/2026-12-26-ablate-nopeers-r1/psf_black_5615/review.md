Important: 0, Nit: 2, Pre-existing: 0
No blocking issues

I couldn't run anything this time: Bash was denied partway through, so this review comes from reading the code. I didn't run the test suite, the new case, or the crash example from the body.

The fix sits in the right place, and I checked how it behaves:
- **Which comments it affects.** `list_comments` marks a comment `STANDALONE_COMMENT` only when it isn't on the first line of the prefix (`src/black/comments.py:145-148`). So the new early return only reaches own-line `# fmt: skip` comments that come after a blank line or another comment line.
- **Why the change is needed.** Without a blank line, the comment is a `token.COMMENT` and already hits the existing check at `src/black/comments.py:281` (`if is_fmt_skip and prev.type in WHITESPACE: return False`). The PR applies that same rule to the standalone case, which matches the body's explanation.
- **What still works.** The cases inside brackets that the body names still reach `True`, because the previous leaf there is a bracket or a token, not whitespace (`fmtskip_in_parens.py:7`, `fmtskip_after_bracket_with_comment.py:7,13,19`).
- **`# fmt: off`.** It is unaffected: `is_fmt_skip` is false for it, so `STANDALONE_COMMENT` still returns `True`.
- **CHANGES.md.** The entry is under "Stable style" and carries the PR number (#5615).
- **Stability policy.** This fits `docs/the_black_code_style/index.md:33-38` ("We may still fix bugs where _Black_ crashes"). The other output it changes (blank lines removed or added) is for input that wasn't Black-formatted to begin with.
- **AI use.** The body discloses it. The maintainers' bar (#5372, #5407: "look over what the AI did") is met by the root-cause write-up and the targeted test.

### Nits

**1. The new condition repeats a check that already exists a few lines down.**
`src/black/comments.py:273` adds `not (is_fmt_skip and prev is not None and prev.type in WHITESPACE)`. That is the same test as `src/black/comments.py:281-282`, except for the `None` guard. Since `prev` is now computed first anyway, it's simpler to move the existing check above the `STANDALONE_COMMENT` return:

```python
prev = preceding_leaf(leaf)
if is_fmt_skip and prev is not None and prev.type in WHITESPACE:
    return False
if comment.type == STANDALONE_COMMENT:
    return True
if not prev:
    return True
if is_fmt_off and prev.type not in WHITESPACE and prev.type != STANDALONE_COMMENT:
    return False
return True
```

This gives one rule in one place instead of two copies that could drift apart. It also gets rid of the negated compound expression, which takes a second read.
Basis: read

**2. The test doesn't include the crash case from the body.**
The body's headline crash is `import a` followed directly by `# foo  # fmt: skip`, with no blank line between them. The crash comes from the first pass adding a blank line after the import and the second pass then merging. `tests/data/cases/fmtskip_own_line_between_statements.py:3-7` has `import os`, then a blank line, then `x   =   1`. That tests the root cause but never exercises the import → added blank line → merge sequence. Case tests run the stability check, so adding those two lines would guard the exact crash the CHANGES entry names. Without it, the guard depends on the more general case still covering it.
Basis: read

Lean: -2 lines possible
