Important: 0, Nit: 2, Pre-existing: 0
No blocking issues

The fix is right. In `crates/ignore/src/pathutil.rs:155-162`, the Unix `file_name` now returns `None` only when the last component is exactly `.` or `..`. All the old return-`None` cases still do: `.`, `..`, `a/.`, `a/..` and the empty path. Names like `.foo.`, `...` and `x.` now return their name, which is what `std::path::Path::file_name` returns on Unix. Paths with a trailing slash behave as before: `a/b/` gave `Some("")` before and still does. I checked both callers of `file_name`:
- `is_hidden_path_only` (`pathutil.rs:85`)
- `Types::matched` (`types.rs:275`)

Neither has an input the change breaks. The walker test uses the module's existing helpers (`tmpdir`, `wfile`, `mkdirp`, `assert_paths` at `walk.rs:2204-2287`) and follows the pattern of the tests next to it. The body explains the change in plain prose. Nothing in it or the diff points to a breach of `AI_POLICY.md`.

## Nits

1. **The body leaves out a second behavior change in file-type matching.** `Types::matched` in `crates/ignore/src/types.rs:275-283` also calls `file_name`. Before this change, a file like `foo.` got `None` there:
   - With a type selected (`-t rust`), it went straight to `Match::Ignore(Glob::unmatched())`.
   - With only negated types (`-T foo`), it went to `Match::None`.

   Now the name `foo.` is checked against the type globs. In practice this is also a fix, since a glob that matches `foo.` now applies to it. But the change reaches `-t`/`-T` as well as hidden-file filtering, and the body only talks about hidden files. One sentence in the body would cover it.

2. **The doc comment on `file_name` is now ambiguous.** `crates/ignore/src/pathutil.rs:140-141` still says "If the path terminates in `.`, `..`, or consists solely of a root of prefix, this will return `None`." Someone reading "terminates in `.`" could take it to mean a trailing dot byte, which is exactly the reading this PR removes. Suggested wording: "if the final component is `.` or `..`". The new inline comment at lines 157-158 says this correctly, so the doc comment could just adopt it.

## Lean

- `file_name_basic` (`pathutil.rs:180-185`) only tests inputs whose behavior the PR doesn't change (`a`, `a/b`, `/a/b.txt`). It can go.
- `hidden_trailing_dot` (`pathutil.rs:208-217`) mostly repeats what the walker test `hidden_with_trailing_dot` (`walk.rs:2400-2433`) already checks from end to end. That walker test fails without the fix. Its only extra coverage is the `a/.` and `a/..` cases, and `file_name_dot_components` already covers those at the `file_name` level.

Keeping `file_name_dot_components`, `file_name_trailing_dot` and the walker test gives one test for the new behavior and one for the cases that must still return `None`.

Lean: -17 lines possible

I would merge this. The doc-comment rewording is worth doing first, but it isn't required.
