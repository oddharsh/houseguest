Important: 1, Nit: 2, Pre-existing: 0

### Important

**1. The fix guards one caller, but the tree mutation happens in `StringSplitter` and other callers can still reach it.**

- **Where the bug is.** In `src/black/trans.py`, `StringSplitter.do_transform` calls `insert_str_child_factory(LL[string_idx])` at line 1684. That function calls `string_leaf.remove()` at line 2811, which takes the string out of the tree. Only later, at lines 1738–1748, does `do_transform` check `max_break_width < 0` and return `TErr("Unable to split ... at such high of a line depth")`. By then the leaf is gone and nothing puts it back. The PR body names this as the root cause: "after it has already taken the string out of the tree."
- **What the PR does instead.** It adds a guard in only one place: the `_prefer_paren_wrap_match` branch of `StringParenWrapper.do_splitter_match` (diff `trans.py:2098-2107`).
- **Paths that are still open.** Every other match in `StringParenWrapper` still wraps a string onto a line one level deeper and then hands it to `StringSplitter`:
  - `_return_match`
  - `_assign_match`
  - `_dict_or_lambda_match`
  - `_binary_match`
  - `_trailing_comma_tuple_match`
- **Example input.** `x = "aaaa bbbb"` with `--unstable --line-length=3`. The string has a space, so the no-spaces guard at lines 2139–2154 doesn't block the wrap. The wrapped line is at depth 1, which gives `max_break_width = 3 - 1 - 4 < 0`. That hits the same remove-then-bail sequence. A `return "..."` nested about 20 levels deep at the default line length hits it too.
- **Fix.** Move the `max_break_width` computation and its `TErr` above `insert_str_child_factory`. `max_break_width` only depends on `line.depth` and `self.line_length`, so the move is safe. That fixes the bug at its source for every caller. It would probably also let `_wrapped_line_can_fit` and its new `TErr` be deleted. If they stay, add a test case for at least one non-collection path, such as an assignment.

### Nit

**2. The new helper repeats limits that are already computed elsewhere in the file.**
- `_wrapped_line_can_fit` (diff `trans.py:2159-2173`) hand-copies the inner-line limit from `StringSplitter.do_transform`: the `self.line_length - 1 - new_depth * 4 >= 0` test matches lines 1738–1742. Nothing ties the two together, so changing one can silently break the other.
- Its first branch also repeats the width check in the existing block a few lines below (line 2145: `self.line_length - ((line.depth + 1) * 4)`).
- The new `TErr` message is nearly identical to the existing one at lines 2151–2153.
- If you keep a guard here after fixing (1), fold it into the existing block at lines 2139–2154 rather than adding a second near-copy.

**3. The real-file numbers in the PR body can't be checked.**
- The body says "1,486 real files … 16 test case results and 2 files that crash on main now format". It doesn't name the corpus or the command used.
- Either name them (e.g. the diff-shades projects) or drop the sentence. The test case already supports the claim that matters.

Lean: -16 lines possible. Fixing (1) at its source in `StringSplitter` (moving the existing check, net zero lines) would let you delete `_wrapped_line_can_fit` and its call site.
