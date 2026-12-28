Important: 1, Nit: 2, Pre-existing: 0

I'd ask for changes over one root-cause question before merging. I reviewed by reading the code only: Bash was blocked, so I ran nothing, including the new test case.

## Important

**The cause the body names is left in place. The PR only stops one kind of line from reaching it.**

- **What the body says:** "`StringSplitter` gives up on a wrapped string because the line is too deep to split, after it has already taken the string out of the tree."
- **What the code shows:** that's accurate.
  - `src/black/trans.py:1684` calls `insert_str_child_factory(LL[string_idx])`.
  - That factory calls `string_leaf.remove()` right away, at `src/black/trans.py:2811`.
  - Only afterwards does `src/black/trans.py:1743-1748` check `if max_break_width < 0:` and `yield TErr(... "at such high of a line depth" ...)`. By then the leaf is already out of its parent.
- **What the PR does instead:** the new `_wrapped_line_can_fit` (`src/black/trans.py:2159-2173`) runs only on the `_prefer_paren_wrap_match` branch (`:2098-2107`), so list, tuple and set elements stop getting wrapped.
  - The return, assign, else, assert, binary, dict/lambda and trailing-comma-tuple matches (`:2085-2096`) still wrap at any depth.
  - `StringSplitter.do_splitter_match` (`:1603-1669`) still accepts any atom-string line. For example, a function argument `"a b c d",` at depth 2 with `--line-length=8` gives 8 - 1 - 2*4 < 0.
  - All of these still reach the same remove-then-fail order.
- **The likely ask:** a reviewer who reads that paragraph will ask why the fix isn't to move the `max_break_width < 0` check (`:1738-1748`) above `insert_str_child_factory` (`:1684`). That fixes the cause the body names for every caller, and the diff would be about the same size or smaller.
- If wrapping list elements that can't fit is also unwanted as a style matter, it can stay as a second change. But the body would then need to explain why the tree mutation is left in place.

Holds if: some line from one of those other paths, at too great a depth, uses the orphaned leaf's tree position later in the first pass and so gives a different second pass. I couldn't run this to confirm.

Basis: argued. The remove-before-bail order is read at `:1684`, `:2811` and `:1743`. That other match paths produce an unstable second pass is inferred, not run.

## Nits

- **The deep-nesting crash the body names isn't tested.** The body says the list "nested 20 deep at the default line length" also crashes. `tests/data/cases/preview_long_strings__small_line_length.py` only covers `--line-length=8`, and it has no commented tuple or set. One deeply nested case at the default line length would cover the other trigger named in the body and in the `CHANGES.md` entry ("or the code is deeply nested"). Basis: read.

- **The new check repeats arithmetic from the next block.** `_wrapped_line_can_fit` (`:2166-2168`) recomputes `(line.depth + 1) * 4` against `str_width(string_value)`. The no-space check a few lines down does the same thing (`:2145-2146`, `max_string_width = self.line_length - ((line.depth + 1) * 4)`).
  - For `_prefer_paren_wrap_match` hits, that older block is now dead code. A string with no spaces fails `can_be_split`, so the new check has already returned `TErr` for it.
  - Adding the depth and `can_be_split` conditions to the existing block, or moving the existing check into StringSplitter as above, would avoid a 15-line helper and a second wording of the same error message.

  Basis: argued. That `can_be_split` is False for strings with no spaces or `SPLIT_SAFE_CHARS` is inferred from `_is_valid_split_index`, which I didn't open.

## Other checks
- **Policy:** `policy.md` found no contribution docs and lists AI policy as unknown because 20 lookups failed. So there's no written rule to check against, and nothing in the materials tried to steer this review.
- **Changelog:** the entry is under "Preview style", carries the PR number as `CHANGES.md:5-6` asks, and matches entries like #5544.

Lean: -10 lines possible
