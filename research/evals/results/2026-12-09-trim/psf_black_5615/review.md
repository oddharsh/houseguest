Important: 0, Nit: 3, Pre-existing: 0
No blocking issues

I read the diff, the body, `comments.py` around the change, the stability policy (`docs/the_black_code_style/index.md:24-49`), the CHANGES section, and the existing own-line `# fmt: skip` cases. I couldn't run anything (Bash was denied here), so the test-suite and corpus claims in the body are unverified by me.

The diagnosis holds up in the code. At base, `_is_valid_standalone_fmt_comment` returned `True` for every `STANDALONE_COMMENT` before it reached the `is_fmt_skip and prev.type in WHITESPACE` check at `src/black/comments.py:281`. A comment only becomes `STANDALONE_COMMENT` when it isn't on prefix line 0, so a blank line or a comment above it was enough to bypass that check. `# fmt: off` keeps its old behavior. The bracket cases keep it too, because their `prev` is the bracket and not whitespace.

I checked the stability policy against the input shapes this touches. The blank-line input was never a base fixed point, because base removed the blank line. The base output (`x = 1\n# foo  # fmt: skip`) puts the comment on prefix line 0, so HEAD takes the same path as base and leaves it alone. I found no Black-formatted file that this changes.

### Nits

1. **`src/black/comments.py:269-273`: the fmt: skip rule now lives in 2 places.** The new return repeats the check at line 281. Letting standalone `# fmt: skip` fall through to the existing checks gives the same results for all 3 `prev` cases (None → True, whitespace → False, other → True). It also keeps `preceding_leaf` where it was:
   ```python
   if comment.type == STANDALONE_COMMENT and not is_fmt_skip:
       return True
   ```
   With that, the moved `prev = ...` line and the new comment can go, and the rule stays in one place.

2. **`tests/data/cases/fmtskip_own_line_between_statements.py`: the crash from the body isn't pinned.** The body's headline is `import a\n# foo  # fmt: skip\n\n` crashing with "produced different code on the second pass." The case file covers the blank-line-then-comment shape but not that input. The case runner already checks stability, so adding those 3 lines turns the crash into a regression test.

3. **`pr-body.md:42`: the "🤖 Generated with Claude Code" footer duplicates the disclosure on line 40.** cobaltt7 has said AI use is fine when the author has reviewed the work (#5372, #5407). The plain disclosure sentence says that. The tool footer adds nothing, and it reads as an unreviewed paste.

Lean: -2 lines possible

I'd merge this once the crash input is in the test file.

---

**Teaching note.** Nit 1 uses the lens about a rule needing one owner. "A `# fmt: skip` whose previous leaf is whitespace is ignored" is an **invariant**: a fact that should hold every time the function answers. Before this PR, the early `return True` meant the rule held only for comments on prefix line 0. The PR fixes that by writing the rule a second time in the early branch. Two copies can drift apart later, and that drift is how this bug started: the `# fmt: off` shortcut grew to cover a case it was never meant for. The same shape shows up 5 lines further down: `is_fmt_off` has its own `prev` check at line 279, and the early return also skips it.

**To check yourself**

Background: a `STANDALONE_COMMENT` here is a comment that `list_comments` (`comments.py:145-148`) found on prefix line 1 or later, or one in front of the end-of-file marker. The early return at line 270 runs before the `is_fmt_off` check at line 279, which rejects `# fmt: off` when the previous leaf is real code.

Where to look: read lines 270-280 on HEAD, then trace a `# fmt: off` that sits on its own line, below another comment, right after the `(` of a call.

After the early return in Nit 1 is narrowed to `not is_fmt_skip`, does the line-279 check ever run for a standalone `# fmt: off`, and what would change if it did?

Hint: start from what `preceding_leaf` returns for a leaf just inside `(`, then ask whether `(` is in `WHITESPACE`.
