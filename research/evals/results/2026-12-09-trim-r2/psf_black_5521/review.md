Important: 1, Nit: 1, Pre-existing: 0

I couldn't run anything here because Bash was denied. Everything below comes from reading the code. I have not executed either finding.

### Important

**The crash's root cause in `StringSplitter` stays, and the PR only routes around it**

- `src/black/trans.py:1684` compared with `src/black/trans.py:1743`. In `StringSplitter.do_transform`, line 1684 calls `insert_str_child_factory(LL[string_idx])`. That function runs `string_leaf.remove()` at `trans.py:2811` and pulls the string out of the tree straight away. Only after that does line 1743 check `max_break_width < 0` and `yield TErr("Unable to split ... at such high of a line depth")`. So when the transform bails, the tree has already been changed.
- The PR body names this as the cause ("gives up on a wrapped string because the line is too deep to split, after it has already taken the string out of the tree"). But the fix doesn't touch `StringSplitter`. It adds `_wrapped_line_can_fit` (`trans.py:2100-2107`, `2159-2173`) so that `StringParenWrapper` doesn't build one of the lines that trigger it.
- Any other line that `StringSplitter.do_splitter_match` accepts at that depth still reaches the half-mutated tree. The matcher accepts a line that is just a string and an optional comma, in any bracket, not only a list, tuple or set. One such case at `--line-length=8`:
  ```python
  foo(
      bar(
          "so I should be braked",  # c
          x,
      )
  )
  ```
  The string line has depth 2. Its parent is an arglist, so `_prefer_paren_wrap_match` returns None and the new guard never runs. `StringSplitter` matches the line, removes the leaf, then fails the depth check at line 1743. I haven't confirmed that this input gives a second-pass mismatch.
- Moving the `max_break_width` computation and its `TErr` above `insert_str_child_factory` is a few lines and fixes every caller at once. A maintainer who reads the body's own diagnosis will ask why the shared code wasn't fixed.
- The paren-skipping change can stay; it fits #5544 ("Avoid adding redundant parentheses around unsplittable strings"). But on its own it treats one symptom.

### Nit

- **The test doesn't cover all the cases the body says are fixed.** `tests/data/cases/preview_long_strings__small_line_length.py` only covers line length 8. The body also says "the list nested 20 deep at the default line length" crashes on main. That's the case real users are more likely to hit, and adding a `--unstable` case for it at the default line length would lock it in.

No blocking issues beyond the one above. The CHANGES.md entry is in the right place under Preview style and cites the PR number, as the file's header comment asks. I wouldn't merge this until the `StringSplitter` ordering is fixed, or the body explains why it was left alone.
