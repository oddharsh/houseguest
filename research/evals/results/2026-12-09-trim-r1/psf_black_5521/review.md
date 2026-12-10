Important: 0, Nit: 2, Pre-existing: 0
No blocking issues

I would merge this.

I couldn't run anything here because Bash was denied, so this review comes from reading the code. I checked the body's claims against `src/black/trans.py`:

- **The root cause it gives is accurate.** `StringSplitter.do_transform` calls `insert_str_child_factory(LL[string_idx])` at `trans.py:1684`. That call removes the string from the tree. The depth check comes later, at `trans.py:1743`, and returns `TErr("Unable to split ... at such high of a line depth")` after the leaf is already gone.
- **The new check matches the splitter's limit.** The wrapped line is built with `depth=line.depth + 1` (`trans.py:2549`). `_wrapped_line_can_fit` tests `line_length - 1 - new_depth * 4 >= 0`, which is exactly `max_break_width` from `trans.py:1738-1743` at that depth.
- **It only reaches the paren-wrap path for list, tuple and set elements.** In that path, `_prefer_paren_wrap_match` (`trans.py:1452-1457`) used to let a string through when it couldn't be split, as long as the line had comments. Those strings are now left alone when they wouldn't fit anyway. The existing check for strings with no spaces (`trans.py:2141-2154`) still runs for the other matchers, so the new helper doesn't make it redundant.
- **`StringSplitter` still defers to the wrapper at `trans.py:1606`.** That means strings the wrapper now skips stay exactly as written, which is what the body says and what the test expects. The test has no `# output` section, so it asserts the input comes back unchanged.

## Nits

1. **The root cause the body names is still in the code** (`src/black/trans.py:1684` vs `:1743`). `StringSplitter.do_transform` still removes the string from the tree before the depth check that can make it give up. This PR keeps the list, tuple and set path away from that state. Other `StringParenWrapper` matchers can still create a wrapped line deeper than `line_length - 1`, for example `_return_match` or `_assign_match` with a string that contains spaces. Moving the `max_break_width < 0` check above `insert_str_child_factory` would make `StringSplitter` give up without touching the tree. I couldn't run any input through the other matchers, so I'm not claiming they crash. A maintainer may still ask why the PR works around the bug instead of reordering those lines, so it's worth one sentence in the body.

2. **The deep-nesting case in `CHANGES.md` and the body has no test** (`tests/data/cases/preview_long_strings__small_line_length.py`). The body says "the list nested 20 deep at the default line length" crashes on main, and the changelog says "or the code is deeply nested". The new test only covers `--line-length=8`. Adding a deeply nested commented list at the default line length would cover the second trigger the changelog names.

**Policy:** Black has no written AI policy. Maintainers have rejected AI-generated PRs that weren't reviewed (#5372, #5407). This PR is focused and its body explains a correct root cause, so I see nothing that would get it closed on those grounds.
