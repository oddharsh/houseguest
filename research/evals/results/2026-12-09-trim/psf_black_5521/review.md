I read the diff, the body, the policy sweep, and the code around both transformers in `src/black/trans.py`. Bash was denied in this session, so I couldn't run Black or the test suite. Every case below comes from reading the code, and the one marked unverified is the first thing I'd run.

Important: 1, Nit: 3, Pre-existing: 0

## Important

### The crash's root cause stays in `StringSplitter`, and other paths can still reach it

- **`src/black/trans.py:1684` with `:1743-1748` (not in the diff; the PR routes around it).** `do_transform` calls `insert_str_child_factory(LL[string_idx])` at line 1684. That factory runs `string_leaf.remove()` immediately (line 2811), which orphans the string from the tree. Only afterwards, at 1743, does the function check `max_break_width < 0`, yield `TErr`, and return. The tree is left missing the string. The body describes exactly this ("gives up ... after it has already taken the string out of the tree").
- The new guard at `trans.py:2098-2107` covers only the `_prefer_paren_wrap_match` path. The other matchers still hand `StringSplitter` a line it bails on after orphaning. Those are `_return_match`, `_assign_match`, `_binary_match`, `_dict_or_lambda_match` and `_trailing_comma_tuple_match`.
- The older guard at 2139-2154 only fires for strings with no space and no `SPLIT_SAFE_CHARS`.
- Concrete case (unverified, since I couldn't run it): `--unstable --line-length=8` on `if a:\n    x = "aaa bbb ccc"`.
  - `_assign_match` wraps the string.
  - The wrapped line sits at depth 2, so `8 - 1 - 2*4 = -1`.
  - `StringSplitter` then removes the leaf and bails.
  - This is the same mechanism the body blames for "produced different code on the second pass."
- The same applies at the default line length past about 20 levels of nesting, which is the depth the body already calls reachable.
- A maintainer would ask for two things:
  1. Move the depth check above the `insert_str_child_factory` call, or confirm another layer rolls the tree back.
  2. Add a test for a non-collection case.
- The PR body should also stop implying the crash class is closed.

## Nits

- **The new helper duplicates checks the file already has.**
  - `_wrapped_line_can_fit` at `trans.py:2159-2173` re-derives StringSplitter's depth bound. Its `self.line_length - 1 - new_depth * 4 >= 0` mirrors `max_break_width` at 1738-1743.
  - It also overlaps the existing "won't fit and can't be split" block at 2139-2154, which uses `(line.depth + 1) * 4`. For the prefer-paren path, that older block is now dead whenever the new guard rejects.
  - The body says Black "already does" this for strings without spaces. Widening that one block (drop the no-space precondition, test `can_be_split` and the depth bound) would put the rule in one place instead of two. The two copies can drift as they stand: the new one ignores `SPLIT_SAFE_CHARS`, and the old one ignores depth.
- **The test covers less than the body claims.** `tests/data/cases/preview_long_strings__small_line_length.py` runs only at `--line-length=8` and depth 1. The body says the crash also hits line lengths 1 to 7 and "the list nested 20 deep at the default line length," and neither case is pinned. The commented case (`c3`) exists only as a list, though the body says the tuple and set crash too. One deep-nesting case at the default line length would pin the second trigger.
- **The body asserts verification without showing any of it.** It claims "1,486 real files," "16 test case results and 2 files" and "one tuple where main split a string bare" with no command, corpus name, or output. The maintainers on this repo have rejected PRs they judged unreviewed AI output (cobaltt7 on #5372, #5370, #5407; ichard26 on #5089, per `policy.md`), so unbacked numbers are worth a collapsed block or a pointer to the diff-shades run.

Lean: -10 lines possible (fold `_wrapped_line_can_fit` and its call site into the existing block at 2139-2154).

I wouldn't merge yet. The wrap-skip itself looks right and improves output at small line lengths, but it routes around the tree-corruption bug the body names instead of fixing it.

## What this review leaned on

The finding above uses the oracle lens. An oracle is the thing that says an output is right without trusting the code that produced it. Black has a strong one built in: format twice and require the same output. That second-pass check is what caught this bug.

The PR adds one example test of that check, for collections. The bug itself lives one layer down. `do_transform` mutates shared state, then can return an error, and the caller has no way to undo the mutation. That makes any `TErr` path after line 1684 a source of crashes, however the caller arrived there. The same mutate-then-maybe-fail shape shows up wherever a transformer edits the tree before its last precondition check.

**To check yourself**

Background: an *invariant* is a fact that must hold whenever other code can observe the state. Here the invariant is "a transformer that returns `TErr` leaves the syntax tree as it found it." `rhs` and the other transformers in `linegen.py` rely on it when they fall back to the next transformer after a `TErr`.

Where to look: trace `StringSplitter.do_transform` from line 1679 to 1748, and note which statement first changes the tree.

What's the smallest reordering inside `do_transform` that restores that invariant for the depth bail, and which input in this PR's own test file would show whether it's enough on its own, without the new `StringParenWrapper` guard?

Hint: ask what the first pass would print for `"so I should be braked"` if the string stayed in the tree but the parens StringParenWrapper added stayed too.
