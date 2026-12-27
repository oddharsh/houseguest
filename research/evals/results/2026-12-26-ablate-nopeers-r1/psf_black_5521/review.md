I couldn't run anything: Bash was denied partway through, so I didn't run the test suite or check the new test against `base`. Every finding below comes from reading the code. The changelog entry, its section, the PR number and the test format all follow `docs/contributing/the_basics.md`.

Important: 1, Nit: 2, Pre-existing: 0

### Important

**Root-cause bug class: StringSplitter changes the tree and then bails out without restoring it**

- `src/black/trans.py:2098-2107`: the PR body names the real cause itself: StringSplitter "gives up … after it has already taken the string out of the tree". The code confirms it:
  - `src/black/trans.py:1683`: `insert_str_child = insert_str_child_factory(LL[string_idx])` runs first.
  - `src/black/trans.py:2811`: that factory immediately does `string_child_idx = string_leaf.remove()`.
  - `src/black/trans.py:1739-1745`: only later does `do_transform` check `if max_break_width < 0: yield TErr("Unable to split … at such high of a line depth") ; return`. Nothing puts the leaf back.

  The PR doesn't fix that. It adds a guard to one of StringParenWrapper's match paths (`_prefer_paren_wrap_match`) so that path never reaches the bad state. The paths that run before it in `do_splitter_match` (`_return_match`, `_assign_match`, `_binary_match`, `_dict_or_lambda_match`, `_trailing_comma_tuple_match`, lines 2085-2096) also wrap a string one level deeper and hand it to StringSplitter. None of them gets the new check. The existing check at 2139-2152 only covers strings with no spaces.

  A possible failing case: `x = "aaaaaa bbbbbb cccccc"` under `--unstable --line-length=4`. The wrapped string sits at depth 1, so `max_break_width = 4 - 1 - 4 < 0`. That is the same early return, taken after the leaf was removed. The direct fix is to move the `max_break_width < 0` check above `insert_str_child_factory` in `StringSplitter.do_transform`. That fixes every caller at once and might make the new helper unnecessary.

  Holds if: one of those other match paths really does reach `StringSplitter.do_transform` with `max_break_width < 0` and produces the same second-pass difference. I worked this out but didn't run it, and the denied shell blocked running the example.

  Basis: argued. The tree mutation and the late return are read from the lines quoted above. The inferred step is that the other wrap paths reach it the same way.

### Nits

- `src/black/trans.py:2171-2173`: `self.can_be_split(...) or self.has_custom_splits(...)` repeats the check `_prefer_paren_wrap_match` already makes at `src/black/trans.py:1452-1457`. The only difference is when `line.comments` is set. The existing "no spaces" check at 2139-2152 also has the same shape: `str_width(string_value) > line_length - (depth+1)*4`, then `has_custom_splits`. So the logic now lives in three places for one wrap decision. If the guard stays where it is, folding it into the existing block next to it would avoid a fourth copy.
  Basis: read

- `tests/data/cases/preview_long_strings__small_line_length.py`: the body says the bug also happens "nested 20 deep at the default line length". The test only covers `--line-length=8`, so the deep-nesting route has no regression test.
  Basis: read

The body's claims about the test results and the 1,486-file comparison have no evidence I could check, since there's no ledger and I couldn't run anything.

I wouldn't merge yet. First I'd ask why the fix isn't in StringSplitter, or for a test showing the other wrap paths can't hit this.

Lean: -4 lines possible
