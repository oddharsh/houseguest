No blocking issues. I'd merge this once the body mentions the file-type side effect.

Important: 0, Nit: 2, Pre-existing: 0

The fix is correct and small. The old Unix `file_name()` returned `None` for any path whose last byte was `.`. The new code at `crates/ignore/src/pathutil.rs:156-162` returns `None` only when the last component is exactly `.` or `..`. Cases that behaved correctly before still do: an empty path, `.`, `..`, `a/.`, `a/..`, and a trailing slash or `/`, which give `Some("")` before and after. The walker test at `walk.rs:2400` covers the regression end to end and checks both the default and `hidden(false)` results.

On the AI policy: the body explains the cause, the fix and the tests in plain first-person prose. Nothing in it reads as pasted model output, so I have nothing to quote against `AI_POLICY.md`.

### Nit

1. **The body leaves out a second behavior change: how file types (`-t`/`-T`) match.** `file_name()` has one other caller, `Types::matched` at `crates/ignore/src/types.rs:275`. Before this PR, a file whose name ended in `.` returned `None` there. With a type selected it was always ignored (`types.rs:277-278`); without one it got `Match::None`. Now its name is checked against the type globs.
   - Example: with `rg -tmake`, a file named `Makefile.` used to be skipped. It now matches the `Makefile.*` glob and gets searched.
   - Example: with `-T`, a file like `foo.` can now be excluded by a matching glob, where before it got `Match::None`.

   This is arguably also a fix, but the title and body only talk about hidden files. One sentence in the body would let the maintainer judge it knowingly. No test covers this path.

2. **`file_name_basic` (`pathutil.rs:180-185`) only tests behavior the diff doesn't change.** `a`, `a/b` and `/a/b.txt` gave the same result before. Taken together, `file_name_dot_components`, `file_name_trailing_dot` and the walker test already pin both sides of the changed branch. Dropping `file_name_basic` loses nothing.

Lean: -6 lines possible
