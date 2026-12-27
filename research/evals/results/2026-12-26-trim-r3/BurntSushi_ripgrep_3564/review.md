Inputs are read. I checked the change against both callers of `file_name` and against Windows behaviour; I'm writing up the verdict now.

Important: 0, Nit: 2, Pre-existing: 0
No blocking issues

**Is the fix right?** Yes. Before this PR, the Unix `file_name` at `crates/ignore/src/pathutil.rs:151-163` returned `None` for any path whose last byte was `.`. So `is_hidden_path_only` (`pathutil.rs:85-91`) treated `.foo.`, `.foo..` and `...` as not hidden. Now `None` is returned only when the final component is exactly `.` or `..`. That matches `std::path::Path::file_name` for real names, which is what the non-Unix branch at `pathutil.rs:166-168` already uses. Edge cases behave the same as before: `""` gives `None`, `a/.` and `a/..` give `None`, and `"/"` and `"a/"` still give `Some("")`.

**Callers.** `file_name` has two:
- `is_hidden_path_only`: this is the fix itself. It reaches the walker through `is_hidden_entry` and `IncrementalMatcher` through `is_hidden_path` (`incremental.rs:379,407`).
- `Types::matched` (`crates/ignore/src/types.rs:275`): a file like `x.` used to fall into the `None` arm. That meant `Ignore` under `-t` and `Match::None` otherwise. Now its name is checked against the type globs like any other file. Under `-t` the result is the same unless a glob matches a trailing dot; under `-T` it's the correct behaviour. The body doesn't mention this, but it isn't a regression.

**Tests on Windows.** `file_name_trailing_dot` and `hidden_trailing_dot` aren't `#[cfg(unix)]`, so they also run on Windows, where `file_name` uses `std`. `std` returns `a.`, `.b.`, `...` and `..b..` as normal names. `Path::new("a/.").file_name()` is `Some("a")`, which isn't hidden, and `metadata` fails on a path that doesn't exist, so `!is_hidden_path("a/.")` still holds. Both tests should pass there.

**Policy.** `CONTRIBUTING.md` and `AI_POLICY.md` require a human in the loop and the body in the contributor's own words. Nothing in the diff or body breaks a written rule I can check offline, and there's no ledger to cross-check.

### Nits

1. **Three tests for one cause** (`crates/ignore/src/pathutil.rs:180-217`, `crates/ignore/src/walk.rs:2400-2433`). The walker test `hidden_with_trailing_dot` already fails without the fix and checks both the default and `hidden(false)` results.
   - `file_name_basic` (`pathutil.rs:180-185`) only checks behaviour that was never broken.
   - `hidden_trailing_dot` (`pathutil.rs:208-217`) repeats what the walker test covers, apart from the `a/.` and `a/..` lines, which `file_name_dot_components` already covers at the `file_name` level.

   Keeping `file_name_dot_components`, `file_name_trailing_dot` and the walker test is enough.
2. **Body leaves out the `-t`/`-T` effect** (`pr-body.md`). A sentence saying that names ending in `.` are now checked against `--type` globs instead of being skipped by `types.rs:275` would save the maintainer from finding the second caller on their own.

Lean: -16 lines possible

I would merge this.
