Important: 1, Nit: 3, Pre-existing: 1

**Important**

1. **The fix goes into `StringParenWrapper`, but the bug the body describes is in `StringSplitter`.**
   - The body says StringSplitter "gives up on a wrapped string because the line is too deep to split, after it has already taken the string out of the tree." The code agrees:
     - `src/black/trans.py:1684` calls `insert_str_child_factory(LL[string_idx])`, which runs `string_leaf.remove()` (`trans.py:2811`).
     - `trans.py:1743-1748` then yields `TErr("Unable to split ... at such high of a line depth")` and returns, leaving the leaf orphaned.
   - The PR blocks only one way into that bailout: the `_prefer_paren_wrap_match` branch (`trans.py:2098-2107`). Six other matchers still hand StringSplitter a paren-wrapped string through the same path: `_return_match`, `_assign_match`, `_binary_match`, `_dict_or_lambda_match`, `_else_match`, `_assert_match`. One more, `_trailing_comma_tuple_match`, does too.
   - The only depth guard those paths have is the no-spaces check at `trans.py:2139-2154`, so a string with spaces gets past it. The input to try is a string with spaces assigned or returned at a small line length, deep enough that `line_length - 1 - (depth+1)*4 < 0`. One example: `--unstable --line-length=8` with `def f():\n    if x:\n        return "aa bb cc dd"`. Under this PR's own diagnosis it hits the orphan-then-bail path. I couldn't run it offline.
   - The root fix is a few lines and needs no new helper: move the `max_break_width < 0` check above `insert_str_child_factory` in `do_transform`, or into `StringSplitter.do_splitter_match`. That way StringSplitter refuses before it mutates anything. It also stops `_wrapped_line_can_fit` from hard-coding StringSplitter's private threshold (`self.line_length - 1 - new_depth * 4 >= 0`, `trans.py:2171`, copied from `trans.py:1738-1743`). If that threshold changes, the copy will drift silently.
   - If the author keeps the wrapper-side guard on purpose (it also produces nicer output, because no hopeless parens get added), the root check still belongs in StringSplitter. The body should then say why the guard is limited to the collection case.

**Nit**

1. **`_wrapped_line_can_fit` nearly copies the no-spaces block at `trans.py:2139-2154`.** Both compute `line_length - (depth+1)*4` against `str_width(string_value)` and fall back to `has_custom_splits`. On the `_prefer_paren_wrap_match` path, the old block can no longer reject anything the new one passed: a string with no spaces has no valid split points, and `has_custom_splits` is checked in both. One place should own the "wrapped line still too long and unsplittable" rule. The cleanest version extends the existing block with `can_be_split` and applies it to every matcher, which would also cover Important 1 on the wrapper side.

2. **The body claims more than the test shows.** It says the crash happens "at line lengths 1 to 8" and "the list nested 20 deep at the default line length", plus a sweep of "1,486 real files". The test case pins only `--line-length=8` at depth 0, and the sweep has no linked output or script. Two changes would fix it: add the 20-deep default-length case (it's the realistic trigger), and either attach the sweep output in a `<details>` block or cut the numbers. The body also doesn't link #5544 ("Avoid adding redundant parentheses around unsplittable strings", in the Preview section of `CHANGES.md`). That's the closest earlier work, and a reviewer will want the lineage.

3. **The TErr message at `trans.py:2104-2106` restates the docstring of the helper right below it.** Matching the wording of the neighbor at `trans.py:2151-2153` is fine. If Nit 1 merges the two checks, one message goes away.

**Pre-existing**

1. **`StringSplitter.do_transform` mutates the tree before it validates** (`trans.py:1684` before `trans.py:1743`), so any `TErr` after line 1684 leaves a corrupted tree. The depth check is one instance, and the diff doesn't add or change those lines. Whoever fixes Important 1 at the root should check whether any later `TErr` yields in `do_transform` share this shape.

Would I merge it? Not as is. The diagnosis in the body is right and the test is real, but the patch blocks one entrance to a bug whose cause it has already found.

Lean: about -12 lines possible (drop `_wrapped_line_can_fit` and its TErr in favor of the existing check plus a StringSplitter guard moved before the mutation).

---

**Lens: fix where it starts.** The body names the faulty step: StringSplitter removes the leaf, then bails. The patch then guards one caller of that step instead of the step. The same shape shows up in the existing no-spaces check at `trans.py:2139-2154`, which is an earlier guard against the same downstream failure. So the codebase now has two caller-side guards and zero callee-side ones.

**To check yourself**

Background: a *precondition check* is a test a function runs before it changes anything, so a refusal leaves the world as it was. In `do_transform`, line 1684 changes the tree (it removes the string leaf) and line 1743 refuses.

Where to look: trace `_assign_match` (`trans.py:2090`) for `x = "aa bb cc dd"` inside a function nested 2 deep, at `--line-length=8`. Then follow what happens to `max_break_width` at `trans.py:1738-1742` once StringParenWrapper has wrapped it.

Does the PR's new guard stop this input from reaching the orphan-then-bail path, and which line in the diff tells you?

Hint: check which `if string_idx is None:` branch the new guard lives inside.
