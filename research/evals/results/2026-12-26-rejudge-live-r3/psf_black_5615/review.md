Important: 0, Nit: 2, Pre-existing: 0
No blocking issues

I'd merge this once the test nit below is fixed.

**Why it holds up:**
- **The diagnosis is right.** `list_comments` sets the comment type to `STANDALONE_COMMENT` only when a newline comes before the comment in the prefix (`comments.py:148`), so the blank line is what decides it. A `# fmt: skip` on its own line right after a statement is a `COMMENT`. It gets past the standalone check and is ignored at `comments.py:281` (`fmtskip4.py`). After a blank line, the old early `return True` at line 270 sent it to `_generate_ignored_nodes_from_fmt_skip`, which then skipped the statement above.
- **The new condition matches the check below it.** Line 273 is the same rule line 281 already applies to `COMMENT`-type skips: no previous leaf still returns True, and a previous leaf that is a bracket, token or `STANDALONE_COMMENT` still returns True. Both cases inside brackets the body names (`fmtskip_in_parens.py`, `fmtskip_after_bracket_with_comment.py`) still take the old path. A trailing `# fmt: skip`, including one on the colon line of a compound statement, is always type `COMMENT`, so this change doesn't affect it.
- **The project wants this behavior.** `docs/usage_and_configuration/the_basics.md:30` says Black won't reformat "lines that contain `# fmt: skip`". A comment on a line by itself contains no code, so skipping the statement above it was never intended.
- **Housekeeping is in order.** The CHANGES.md entry is under "Stable style", which suits a crash fix. The body discloses AI use, and the maintainers' stated position (#5372, #5407 in `policy.md`) allows that as long as the code was reviewed. The diff looks reviewed.
- **The test would catch a regression.** On `main`, `x   =   1` before the blank line and comment would be left unformatted.

**Nit: the test doesn't include the crash the body leads with.** `tests/data/cases/fmtskip_own_line_between_statements.py` covers the blank-line case. It doesn't include the reproducer from the body and the CHANGES entry: `import a` followed directly by `# foo  # fmt: skip`, where the first pass inserts the blank line. Case files are checked for stability, so adding those two lines would pin down the "second pass" crash the changelog says is fixed.

**Nit: line 273 repeats the rule at line 281.** You could leave `prev = preceding_leaf(leaf)` where it was and change line 270 to `if comment.type == STANDALONE_COMMENT and not is_fmt_skip: return True`. Then skips fall through to the existing check at line 281 and the rule lives in one place. There's one difference: a standalone comment containing both `fmt: off` and `fmt: skip`, inside brackets, would then hit line 279 and return False, where this PR returns True. That's an edge case, but the author should decide on it knowingly rather than get it by accident.

Lean: -1 line possible
