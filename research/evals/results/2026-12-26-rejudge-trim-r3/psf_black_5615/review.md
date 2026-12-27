Important: 0, Nit: 2, Pre-existing: 0
No blocking issues

I couldn't run anything (Bash was denied), so I haven't checked the claims that the tests pass, that the corpus output is unchanged, or that the new case fails on `main`. Everything below comes from reading the code.

**What I checked**
- **The fix itself:** at `src/black/comments.py:273` the only change is that a `# fmt: skip` on its own line, whose previous leaf is `NEWLINE`/`INDENT`/`DEDENT`, is now ignored. That is the same rule the code already applies at line 281 to the case with no blank line before the comment, which `fmtskip4.py` covers.
- **Behaviour that must not change:** `# fmt: off` keeps the early `return True`. Inside brackets, the previous leaf is a bracket or a token, so `fmtskip_in_parens.py` and `fmtskip_after_bracket_with_comment.py` take the same path as before. The diff edits no existing test expectations.
- **Other callers:** the only caller is `convert_one_fmt_off_pair` (`comments.py:415`), and when the check returns False it just moves on to the next comment. No other path relies on the old behaviour.
- **Stable vs preview:** putting the fix in stable matches how this changelog has handled earlier `# fmt: skip` fixes (#5522, #5538, #5584, #5588, #5586, #5597). The stability policy (`docs/the_black_code_style/index.md:33-38`) allows crash fixes and fixes to code Black never produced.
- **AI policy:** the body says AI was used and what was verified. That fits cobaltt7's rule in #5372 and #5407: AI is allowed if the contributor has reviewed the code.

**Nits**
1. **Duplicated condition** (`src/black/comments.py:273`). `is_fmt_skip and prev is not None and prev.type in WHITESPACE` repeats the check at lines 275–282. Two leaner options: `if comment.type == STANDALONE_COMMENT and not is_fmt_skip: return True`, letting own-line skips fall through to the existing checks; or just move `prev = preceding_leaf(leaf)` up as the diff already does and leave the rest alone. One caveat: falling through also runs the `is_fmt_off` check on a comment that holds both directives, so pick whichever reads clearer to you. Neither would block the merge.
2. **Checklist wording overstates stability** (`pr-body.md:33`). "Code that formatted before formats the same" is not quite right: by the body's own description, `x = 1\n\n# foo  # fmt: skip\n` used to format without crashing and drop the blank line, and now it keeps it. The accurate claim is that code already formatted by Black formats the same. Even that only holds if the "an extra blank line can appear" mid-file case never gave a stable result on `main`. If it did, Black-formatted files with that blank line will now be reformatted, and the body should say so.

Lean: -2 lines possible

I would merge this once the test suite is confirmed green.
