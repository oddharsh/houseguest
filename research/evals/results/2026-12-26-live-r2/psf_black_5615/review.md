Important: 0, Nit: 1, Pre-existing: 0
No blocking issues

I couldn't run anything: the sandbox blocked every Bash call, including running the PR's black on sample inputs. So this review comes from reading the code, and I haven't checked the body's runtime claims (it fails on `main`, the full suite passes, the 162-file corpus gives identical output).

**What I checked**

- **The logic is sound.** In `src/black/comments.py:269-273`, the `STANDALONE_COMMENT` early return now runs the same "previous leaf is whitespace" rejection for `# fmt: skip` that the non-standalone branch already runs at `comments.py:281`. A comment on its own line after a blank line is now treated the same as one with no blank line before it, as the body says.
- **`# fmt: off` is unaffected.** A comment that holds both `# fmt: off` and `# fmt: skip` is now rejected too. But that changes nothing, because `generate_ignored_nodes` (`comments.py:682-684`) already lets skip win over off.
- **Brackets are unaffected.** Inside brackets the previous leaf is `,` or `(`, not whitespace, so those paths don't change. That matches the body's claim about `fmtskip_in_parens.py`.
- **Existing tests agree.** `fmtskip11.py:1-6` (a `# comment 1  # fmt: skip` after two blank lines following a `def`, expected unchanged) still fits the new rule.
- **Stable style is consistent with the project.** Putting this in Stable style matches the many similar `# fmt: skip` fixes already listed there (`CHANGES.md:16-50`). Under the base code, own-line skip after a blank line always deleted that blank line, so already-formatted code shouldn't contain this pattern. That makes a break of the stability policy (`docs/the_black_code_style/index.md:29-38`) unlikely. I couldn't confirm the case where the base code adds an extra blank line, since I couldn't run it.
- **AI disclosure is present.** The PR says what was checked, which matches what the maintainer asked for in #5372 and #5407.
- **Nothing to trim.** The change is three lines with nothing removable.

**Nit**

- **The test doesn't include the crash the body leads with.** The body's headline repro is `import a\n# foo  # fmt: skip\n`, where the first pass adds a blank line and the second pass removes it, giving "produced different code on the second pass". `tests/data/cases/fmtskip_own_line_between_statements.py:3-7` has `import os` followed by a blank line and `x   =   1`, never a skip comment right after an import. The test harness's stability check runs a second pass, so adding the two-line import case would lock in the crash fix itself, not just the blank-line case. Basis: read (`fmtskip_own_line_between_statements.py:1-17` and the body's repro).

I would merge this once the test suite has passed in CI.
