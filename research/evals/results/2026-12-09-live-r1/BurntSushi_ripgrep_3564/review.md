Important: 1, Nit: 1, Pre-existing: 1

**Important**

1. **The body says this fix only affects the hidden check, but it also changes file-type (`-t`/`-T`) matching.**
   - `file_name()` has a second caller: `crates/ignore/src/types.rs:275` in `Types::matched`.
   - Before this PR, a file whose name ends in `.` got `None` there. That meant `Match::None` with no type selected, and `Match::Ignore(Glob::unmatched())` with `-t` (types.rs:277-282). The globs were never checked.
   - Now the name goes into `self.set.matches_into`. Example: `rg --type-add 'dot:*.' -tdot --files` on a tree with `x.` used to list nothing and will now list `x.`. The same goes for any `-T` glob that matches a trailing-dot name, which will now exclude files it used to let through.
   - This is probably the right behavior, but it's a user-visible change in a second subsystem. This maintainer has said "_not_ breaking existing users of ripgrep is way more important to me" (#3052).
   - The body says "`is_hidden_path_only` then sees no file name" and never mentions types. No test covers the types path either.
   - Fix: add a sentence on the type-matching change to the body, and add one `types.rs` test (e.g. a `*.` glob selecting `x.`) so the new behavior is pinned down.

**Nit**

1. **Three unit tests cover the same cause the walker test already covers.**
   - `file_name_basic` (pathutil.rs:180-185) only checks behavior the diff doesn't change.
   - `file_name_dot_components` (189-198) and `file_name_trailing_dot` (200-206) check the same inputs that `hidden_trailing_dot` (208-217) already checks through `is_hidden_path`: `a/.`, `a/..`, `.foo.`, `...`.
   - `hidden_with_trailing_dot` in `walk.rs` is the test that fails when the bug comes back, and `hidden_trailing_dot` covers the `.`/`..` branch, which the walker never produces.
   - Fix: keep those two and drop the three `file_name_*` tests.

**Pre-existing**

1. **The Unix and non-Unix `file_name` disagree on `a/.`, and the doc comment at pathutil.rs:138-141 doesn't say so.**
   - Unix returns `None` for `a/.`, while `std::path::Path::file_name` (the non-Unix branch at line 167) returns `Some("a")`.
   - The new test comment at 187-188 admits the difference. Both the divergence and the doc comment predate this diff, which doesn't change either.

The fix itself is correct and as small as it can be: the new check matches only components that are exactly `.` or `..`. Paths with a trailing slash behave as before (`a/b/` still returns `Some("")`). The walker test fails on base: `.hidden.`, `.hidden..`, `...`, `.dir.` and `.dir./inner` leak into the default listing. I found no AI-policy violation I could quote: the body explains the change plainly and in the contributor's own words. I'd merge once the types change is disclosed.

Lean: -30 lines possible
