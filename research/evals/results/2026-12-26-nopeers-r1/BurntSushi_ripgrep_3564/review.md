Important: 0, Nit: 1, Pre-existing: 0
No blocking issues

The fix is correct and targets the root cause. Before the change, the Unix `file_name` at `crates/ignore/src/pathutil.rs:151-163` returned `None` for any path whose last byte was `.`. Now it checks the final component itself (`name == b"." || name == b".."`), so `.`, `..`, `a/.`, `a/..` and the empty path still give `None`, and names like `.foo.`, `x.` and `...` get a real file name back.

I checked the other callers of `pathutil::file_name`:
- **`is_hidden_path_only` (`pathutil.rs:86`):** this is the hidden-file check the PR is meant to fix.
- **`Types::matched` (`crates/ignore/src/types.rs:275`):** this behavior changes too, but for the better. Before, with a type selected, a file like `x.` hit the `None if self.has_selected => Match::Ignore(...)` branch and was ignored before any glob ran. Now its name goes through the type globs like any other file. The body doesn't mention this. It's a small side effect, not a reason to hold the merge.

The test comment about Windows is accurate: std's `Path::file_name("a/.")` returns `Some("a")`, so putting `#[cfg(unix)]` on `file_name_dot_components` is right. The tests that aren't Unix-only also hold under std on Windows: `"a/..."` and `"a/.b."` are normal components.

I couldn't open git history (Bash was denied), so I didn't confirm whether the old trailing-`.` check was added on purpose. Nothing in the touched files says it was, and the doc comment at `pathutil.rs:138-141` ("terminates in `.`, `..`") reads as being about components, which is what the new code does.

I found no policy problem. `CONTRIBUTING.md` only points to `AI_POLICY.md`, and the body is a plain, specific explanation in prose. Nothing in it looks like pasted AI output that the policy would object to.

### Nit

- **Tests overlap (`crates/ignore/src/pathutil.rs:180-217`).** The PR adds four unit tests plus the walker test `hidden_with_trailing_dot` (`crates/ignore/src/walk.rs:2400-2433`) for a single cause:
  - `file_name_basic` (`pathutil.rs:180-185`) covers behavior the PR doesn't change.
  - `hidden_trailing_dot` (`pathutil.rs:208-217`) checks the same names (`.foo.`, `.foo..`, `...`, `foo.`) that the walker test already checks end to end.

  Keeping the walker test and `file_name_trailing_dot`/`file_name_dot_components` would cover both the regression and the `.`/`..` edge cases. Basis: read

I would merge this.

Lean: -16 lines possible
