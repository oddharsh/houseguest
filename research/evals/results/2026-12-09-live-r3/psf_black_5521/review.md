**Important: 1, Nit: 2, Pre-existing: 0**

The fix works for the reported cases. My main objection is where the guard sits: it blocks one way into a bug that lives in `StringSplitter`, and that bug is still reachable.

### Important

**1. The real bug in `StringSplitter.do_transform` stays; the PR only blocks one way into it**

- **Where the bug is.** The body says the crash happens because `StringSplitter` "gives up on a wrapped string because the line is too deep to split, after it has already taken the string out of the tree." The code agrees:
  - `src/black/trans.py:1684` calls `insert_str_child_factory(LL[string_idx])`.
  - That factory runs `string_leaf.remove()` as soon as it is created (`trans.py:2811`).
  - Then the depth check at `trans.py:1738-1748` (`max_break_width < 0`) returns `TErr` with the leaf already detached from its parent.
  - That `yield TErr` is the only early exit after the removal, and the PR leaves it alone.
- **What the PR blocks.** The new guard at `trans.py:2100-2107` only applies to lines matched by `_prefer_paren_wrap_match`. The other `StringParenWrapper` matchers can still build a line that is too deep for `StringSplitter`. Examples:
  - `_return_match`, `_assign_match`, `_trailing_comma_tuple_match`, etc.
  - Concretely: `return "aaa bbb ccc ddd"` inside a `def`, with `--unstable --line-length=8`. The wrapped line is depth 2, so `8 - 1 - 8 < 0`. The string contains spaces, so the existing no-space guard at `trans.py:2139-2154` doesn't stop it. `StringSplitter` then detaches the leaf and returns `TErr`, the same path the body blames for the crash.
- **Fix.** Move the `max_break_width` computation and its `< 0` check above `insert_str_child_factory` at `trans.py:1684`, so a failed split never changes the tree. That moves lines instead of adding them, and covers every caller. After that, the wrapper guard can stay as a choice about output: leave the elements as written rather than wrap them uselessly. Otherwise, the body should explain why the other matchers can't reach this path.

### Nit

**2. `_wrapped_line_can_fit` copies a limit from `StringSplitter` with nothing tying them together.** `trans.py:2171` (`self.line_length - 1 - new_depth * 4 >= 0`) repeats the `max_break_width` arithmetic from `trans.py:1738-1743`. If someone changes the splitter's limit, the wrapper's check silently drifts. The first half (`trans.py:2168`) also repeats the `max_string_width` comparison a few lines below at `trans.py:2145-2146`.
- `can_be_split` only accepts split points at spaces or East Asian stops (`trans.py:1221-1225`). So for lines that reach `_prefer_paren_wrap_match`, the new guard already covers everything the old no-space block at `2139-2154` checks.
- Fix: put both conditions in one place, for example by changing the existing block's condition when the match came from `_prefer_paren_wrap_match`. Don't keep a second helper with its own error message. Once finding 1 is fixed, the depth half could just call a small helper shared with `StringSplitter`.

**3. The test doesn't cover the deeply nested case at the default line length.** The body says "the list nested 20 deep at the default line length" crashes on main. The new case file only runs `--line-length=8`, at depth 1. The tuple `t3` and set `s3` have no comments, but the body names commented tuples and sets among the crashes; only the list `c3` has comments. One commented, deeply nested element at the default line length would cover both.

Leaving the elements unwrapped is a reasonable output choice for an unstable feature. Once finding 1 is fixed, or the body explains why the other matchers are safe, I'd merge this.

Lean: -8 lines possible (merge `_wrapped_line_can_fit` into the existing guard at `trans.py:2139-2154` rather than adding a second check, helper and error message)
