I'd merge this: Important 0, Nit 2, Pre-existing 1.
No blocking issues.

I couldn't run Black or the tests here (shell access was denied), so all of this comes from reading the code. The body's numbers (16 test cases, 1,486 files, "fails on main") are unverified.

**What I checked**
- **Root cause in the body is accurate.** `StringSplitter.do_transform` calls `insert_str_child_factory(LL[string_idx])` at `src/black/trans.py:1684`, which removes the string leaf (`string_leaf.remove()`, `trans.py:2811`). The depth check only runs afterwards, at `trans.py:1738-1748`, so when it gives up the leaf is already gone from the tree.
- **The new guard copies the existing formulas.** `_wrapped_line_can_fit` (`trans.py:2159-2173`) uses `self.line_length - 1 - new_depth * 4 >= 0`, which is the `max_break_width` test from `trans.py:1738-1743` at the wrapped depth. Its fit test `new_depth * 4 + str_width(...)` matches the no-spaces guard already at `trans.py:2145`.
- **Nothing gets stuck between the two transformers.** When the wrapper declines, `StringSplitter.do_splitter_match` (`trans.py:1606`) still defers to `_prefer_paren_wrap_match`, so neither one acts and the string stays bare. That's what the body says, and StringSplitter couldn't have split it anyway: it was either unsplittable or too deep.
- **No new path for strings that can be split but only past the limit.** `_get_break_idx` falls back to searching right of the limit (`trans.py:1962`).
- **Changelog and policy are fine.** The entry is under "Preview style" with the PR number, which follows the template. Nothing in the diff or body runs against the maintainers' AI comments in `policy.md`.

### Nits

1. **The test doesn't cover the deep-nesting case the changelog names.** `CHANGES.md:66-68` says "or the code is deeply nested", and the body says "the list nested 20 deep at the default line length" crashes on main. But `tests/data/cases/preview_long_strings__small_line_length.py` only uses `--line-length=8` at depth 1. That's the same branch of `_wrapped_line_can_fit`, so it's probably covered in practice. Still, the nested case is the one most users would hit. Adding it at the default line length (a second test file, since flags are per file) would guard the claim as written.

2. **The guard covers only one caller of the code that loses the leaf.** The fix stops `StringParenWrapper` from creating a line where `StringSplitter` would give up. `StringSplitter.do_transform` still removes the leaf at `trans.py:1684` before its depth check at `trans.py:1743`. Moving the `max_break_width < 0` check above `insert_str_child_factory` would fix that for every caller. Today `StringSplitter` also matches strings that `_prefer_paren_wrap_match` rejects, such as call arguments, which don't go through the new guard. I can't name an input that crashes through that path without running Black, so this is a suggestion, not a blocker. The PR's approach also matches the existing guard at `trans.py:2140-2154`.

### Pre-existing

- **The leaf is removed before the bail-out in `StringSplitter.do_transform`** (`trans.py:1684` and `trans.py:1743`), as described in Nit 2. This PR doesn't make it worse or reach it in a new way; it routes one source of it around.
