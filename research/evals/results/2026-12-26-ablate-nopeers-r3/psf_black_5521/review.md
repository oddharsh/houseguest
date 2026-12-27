Important: 0, Nit: 2, Pre-existing: 0
No blocking issues

I couldn't run anything: Bash was denied after the first few reads, so I couldn't run the test suite or Black. Every point below comes from reading the code.

**What I checked**
- **The new check matches the failure it prevents.** It sits in `StringParenWrapper.do_splitter_match` and calls `_wrapped_line_can_fit` (`src/black/trans.py:2156-2173`). Its fallback test is `self.line_length - 1 - new_depth * 4 >= 0`. That is the same arithmetic as the point where `StringSplitter` gives up (`trans.py:1738-1747`: `max_break_width = self.line_length; -= 1; -= line.depth * 4; if max_break_width < 0: yield TErr(...)`). It is computed for the depth the wrapped string will have, one level deeper. So the guard blocks the wrap exactly when that bail-out would fire next.
- **Other ways the split can fail are already handled.** If `StringSplitter` finds no break index, it stops without crashing (`trans.py:1794-1806`, `break`).
- **The guard is narrow.** It only applies to the `_prefer_paren_wrap_match` path, so the other match paths behave as before.
- **Behaviour change in the commented case.** `_prefer_paren_wrap_match` deliberately wraps strings that can't be split when the line has comments (`trans.py:1447-1453`). The new check now turns down those wraps when the result wouldn't fit. That matches the body's point that the line that triggered the crash is no longer created, and `c3` in the test covers it.
- **Housekeeping is in order.** The change is in an unstable feature, so it needs no preview gating. The `CHANGES.md` entry is under "Preview style", next to the other `string_processing` entries. The test file follows the `preview_long_strings__*.py` naming and has no `# output` section, which fits the claim that the elements stay as written.

**Nits**

1. **The body claims a crash the test doesn't cover.** The body says the list "nested 20 deep at the default line length" also crashes on main. The new test (`tests/data/cases/preview_long_strings__small_line_length.py`) only runs at `--line-length=8`. Either add a nested case at the default line length or drop that sentence from the body. Basis: read.

2. **The new helper repeats a check a few lines below it (lean).** `_wrapped_line_can_fit` (`trans.py:2159-2173`) does largely the same job as the existing "no spaces" guard in the same method:
   - That guard (`trans.py:2139-2150`) computes `max_string_width = self.line_length - ((line.depth + 1) * 4)`, checks `has_custom_splits`, and returns a near-identical `TErr` message ("would still be over the specified line length and can't be split further by StringSplitter").
   - A smaller change would widen that block: use `can_be_split` and the `>= 0` depth bound instead of the spaces heuristic, limited to the prefer-paren-wrap match. That would avoid a second helper and a second error message that say the same thing.
   - Keeping both is readable, so I wouldn't hold the merge over it. Basis: read.

I would merge, provided CI passes. I couldn't confirm that here.

Lean: -12 lines possible
