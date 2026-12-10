Important: 0, Nit: 2, Pre-existing: 0
No blocking issues

I couldn't run anything here (Bash was denied), so this review comes from reading the code. I haven't checked the body's claims that the test fails on main, or its results across the 1,486 files.

**What I checked**

- **How the two transformers hand off.** `StringSplitter.do_splitter_match` (`src/black/trans.py:1606`) won't split while `_prefer_paren_wrap_match` still matches. So when `StringParenWrapper` now refuses the wrap, the element stays as written. That is what the new test expects: it has no `# output` section, so the output must equal the input.
- **When the new guard actually fires.**
  - `_prefer_paren_wrap_match` (`trans.py:1452-1457`) already requires the string to be splittable or to have custom splits, unless the line has a comment.
  - So `_wrapped_line_can_fit` (`trans.py:2159-2173`) only changes behaviour in two cases: the depth is too great for `StringSplitter` (it mirrors the check in `trans.py:1738-1748`), or a commented element doesn't fit and can't be split.
  - In the second case the old code wrapped only to move the comment onto the opening paren, and the line still overflowed. Changing that output is allowed under preview/unstable.
- **Its arithmetic.** It uses the same `(depth + 1) * 4` width as the existing no-space check at `trans.py:2145`.
- **Its scope.** It is limited to collection elements. I couldn't construct an input that makes the other matchers (return, assign, etc.) crash the same way, so I'm not flagging the narrow scope.
- **Housekeeping.** The CHANGES.md entry is under "Preview style" and cites the PR number, as the template comment asks. The test file name follows the existing `preview_long_strings__*.py` convention.
- **AI policy.** There is no written rule. Maintainers have commented in #5407, #5372 and #5151 that AI use is allowed as long as the author has reviewed the code. Nothing in the diff or body suggests it wasn't reviewed. The fix is small, targeted and comes with a test.

**Nits**

1. **pr-body.md, line 17: the crash explanation looks inaccurate.** The body says StringSplitter gives up "after it has already taken the string out of the tree". But `StringSplitter.do_transform` returns its depth error at `trans.py:1743-1748`, before `pop_custom_splits` or any `replace_child` call. Any change to the tree that this sentence refers to would come from `StringParenWrapper`'s wrap, not from `StringSplitter`. This maintainer has questioned AI-written PRs before, so the explanation should be checked against the code or reworded to say only what was observed: the wrapped line can't be split, and the closing paren ends up one slot off.

2. **`trans.py:2100-2107` sits next to an overlapping check at `trans.py:2139-2154`.** That older check ("no spaces, too wide, no custom splits → don't wrap") uses the same `(line.depth + 1) * 4` width and an almost identical error message. For the `_prefer_paren_wrap_match` path, the new helper covers everything the old block checks. A one-line comment at the new call site saying how the two relate would stop a later reader from merging or deleting one of them by mistake.

I would merge this once the crash explanation in the body is corrected.
