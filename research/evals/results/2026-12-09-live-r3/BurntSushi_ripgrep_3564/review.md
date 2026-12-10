Callers, docs and tests are checked. Here's the review.

Important: 0, Nit: 3, Pre-existing: 1
No blocking issues

The fix is correct. The old Unix `file_name` returned `None` whenever the last byte was `.`, so names like `.foo.` were not treated as hidden. The new version returns `None` only when the final component is exactly `.` or `..`. Every other case behaves as before: empty input, a trailing `/`, `a/.`, `a/..`. The walker test in `walk.rs` would catch a regression. I would merge after the doc comment fix below.

## Nits

1. **The doc comment now contradicts the code.** `crates/ignore/src/pathutil.rs:140-141` still says "If the path terminates in `.`, `..`, … this will return `None`." For `a/foo.` that path does end in `.`, but the function now returns `Some("foo.")`. The new inline comment at lines 157-158 says the right thing in the wrong place. Fix: reword the doc comment to "if the final component is `.` or `..`" and delete the inline comment. That's net -2 lines.

2. **The body leaves out the second caller.** `file_name` is also used by `Types::matched` (`crates/ignore/src/types.rs:275`), not just by the hidden check. Before this change, a file such as `foo.` gave `None` there: with `-t <type>` it was ignored outright, and with only `-T` it got `Match::None` without being checked against the globs. Now `foo.` is checked against the type globs. In practice nothing changes for the built-in types, since none of them match a trailing dot. Still, the body says "`is_hidden_path_only` then sees no file name," as if the hidden check were the only effect. One sentence saying type matching now also sees these names would let the reviewer confirm it's harmless without hunting for it.

3. **Some of the tests don't add coverage.** `file_name_basic` (`pathutil.rs:180-185`) tests behavior this diff doesn't change. `hidden_trailing_dot` (`pathutil.rs:208-217`) asserts the same thing the walker test `hidden_with_trailing_dot` (`walk.rs`) checks end to end, and the walker test is the one the body says fails without the fix. Keep these:
   - `file_name_dot_components`, which guards the `.`/`..` cases the old code handled.
   - `file_name_trailing_dot`.
   - The walker test.

   Dropping the other two saves about 16 lines and loses no regression coverage.

## Pre-existing

- `file_name("a/")` on Unix returns `Some("")`, while the non-Unix branch (`std`'s `Path::file_name`) returns `Some("a")`. Paths from the walker never end in `/`, so this doesn't reach `rg`, and the PR doesn't touch it.

On the AI policy (`AI_POLICY.md`: "Autonomous agents are not allowed to be used for contributing to this project"): the body reads as written by someone who did the work. It's specific, it has a real reproduction, and it has no filler. I found nothing to flag.

Lean: -18 lines possible
