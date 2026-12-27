Important: 0, Nit: 1, Pre-existing: 0
No blocking issues

I checked the fix against the code. The new `_wrapped_line_can_fit` (`src/black/trans.py:2159-2173`) uses the same depth rule as `StringSplitter.do_transform` (`trans.py:1738-1748`: `line_length - 1 - depth*4 < 0` → give up), applied to the depth the wrapped line will have. That depth is right: `StringParenWrapper` builds the string line with `depth=line.depth + 1` (`trans.py:2549`). The "fits" branch uses the same width rule as the existing no-spaces guard (`trans.py:2145-2146`), so the body is accurate when it says this follows something Black already does. Nothing else changes behavior:
- **`StringSplitter`:** it still refuses these strings because `_prefer_paren_wrap_match` still matches (`trans.py:1606`), so they are left as written, which is what the body says.
- **Tests:** the new test follows the naming and `# flags:` style of the other `preview_long_strings__*` cases.
- **Changelog:** the entry sits under "Preview style" next to the other `string_processing` fixes.
- **AI policy:** nothing in the body or diff would trigger the maintainers' AI-use comments in `policy.md`.

### Nit

- **The cause the body names is still in place for the other match paths (`trans.py:1684` vs `trans.py:1743`).** The body says the crash comes from `StringSplitter` giving up "after it has already taken the string out of the tree", and the code confirms it:
  - `insert_str_child_factory(LL[string_idx])` at line 1684 calls `string_leaf.remove()` (`trans.py:2811`).
  - The depth check that then gives up runs later, at lines 1743-1748, and doesn't put the leaf back.

  The PR only closes the path through `_prefer_paren_wrap_match`. The other matchers (`_return_match`, `_assign_match`, `_binary_match`, …) can still wrap a string that has spaces into a line too deep to split, because the guard at `trans.py:2141` only covers strings without spaces. An example would be `x = "aa bb cc"` at `--line-length=3`. That reaches the same remove-then-give-up sequence. I didn't run it, so I can't say whether it actually crashes. Moving the depth check in `do_transform` above the `insert_str_child_factory` call would remove the hazard for every caller. If that's out of scope, one sentence in the body saying so would head off the obvious reviewer question.

The extra lines are already about as small as they can be: one guard and one 15-line helper that follows the existing check. I don't see any lean cuts worth asking for.

I would merge.
