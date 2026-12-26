Important: 1, Nit: 3, Pre-existing: 0

**Important**

1. **The PR blocks one way into the bug and leaves the bug itself in place.** The body names the real cause: "`StringSplitter` gives up on a wrapped string because the line is too deep to split, after it has already taken the string out of the tree." That happens in `src/black/trans.py`:
   - At `:1684`, `insert_str_child_factory(LL[string_idx])` calls `string_leaf.remove()` (`:2811`) straight away.
   - Only after that, at `:1743-1748`, does `do_transform` check `max_break_width < 0` and yield `TErr`, leaving the leaf detached.
   - The diff doesn't touch either line. It only stops `StringParenWrapper` from creating such a line through the `_prefer_paren_wrap_match` arm (`trans.py:2098-2107`).

   Bug class: StringSplitter reaches `insert_str_child_factory` on a line where `line_length - 1 - depth*4 < 0`. Paths the diff still leaves open:
   - **StringSplitter matching a line directly.** `do_splitter_match` (`:1603-1669`) accepts any line that is a string plus an optional comma. `_prefer_paren_wrap_match` only covers list, set and tuple parents (`:1459-1467`), so call arguments go straight to StringSplitter. Example: `f(\n "I have",  # c\n "so I should be braked",\n)` nested so the argument line sits at depth ≥2 under `--unstable --line-length=8`.
   - **The other StringParenWrapper arms** (`_return_match`, `_assign_match`, `_binary_match`, `_dict_or_lambda_match`, and so on, `:2085-2096`). The only depth guard they get is `:2141-2154`, which applies only to strings with no spaces and no SPLIT_SAFE_CHARS. A spaced string in a `return` or a dict value can still be wrapped onto a line too deep for StringSplitter.

   Smaller fix that covers every caller: in `do_transform`, move the `max_break_width` check above `insert_str_child_factory` (and above `pop_custom_splits` at `:1751`) so the transformer bails before it changes the tree. That's a reordering of existing lines. The `_prefer_paren_wrap_match` guard could then be dropped, or kept for output quality, but it would no longer be what prevents the crash. Also add one non-list case to the test.
   Holds if: running one of the two shapes above on HEAD gives "produced different code on the second pass". I couldn't execute code in this review. The removal at `:2811` before the bail at `:1743` can be read straight from the code.

**Nits**

2. **The new helper nearly duplicates an existing check, and nothing ties it to the code it copies.**
   - `_wrapped_line_can_fit` (`trans.py:2159-2173`) repeats the arithmetic of the no-spaces guard a few lines below (`:2145`, `self.line_length - ((line.depth + 1) * 4)`, plus `has_custom_splits`).
   - Its `self.line_length - 1 - new_depth * 4 >= 0` copies StringSplitter's `max_break_width` calculation (`:1738-1743`) with no comment linking them. If either changes, they drift apart.
   - Once finding 1 is fixed, the depth clause isn't needed here. What's left could be one more condition on the existing `:2141-2154` block instead of a new method plus a second `TErr` message.

3. **The test doesn't cover one case the body says it fixes.** The body says the list "nested 20 deep at the default line length" crashes, but `tests/data/cases/preview_long_strings__small_line_length.py` only runs at `--line-length=8` with depth-1 elements. A regression that only shows up through depth (not line length) wouldn't be caught. One deeply nested case at the default line length would cover it.

4. **The body's evidence can't be checked from what's in the PR.** "1,486 real files", "16 test case results and 2 files that crash on main now format" and "one tuple where main split a string bare" come with no list of files, script or diff-shades output. Either attach the corpus and command or cut it down to the test-case claim, which a reviewer can check.

Lean: -15 lines possible. Dropping `_wrapped_line_can_fit` and its call site once the bail-out is reordered (finding 1) saves about 23 lines and adds back about 8 for the reorder and the folded-in condition (finding 2).

Not mergeable as it stands: it hides the crash for list, set and tuple elements, but the tree-mutation-before-bail it describes is still there for the other paths.
