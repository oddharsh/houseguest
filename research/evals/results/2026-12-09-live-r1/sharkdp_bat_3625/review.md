Important: 3, Nit: 0, Pre-existing: 0

### Important

**1. It removes paging that the project added on purpose, and the body doesn't say why that choice was wrong.**
- **What the project chose:**
  - `CHANGELOG.md:78`: "Add paging to `--list-themes`, see PR #3239". Paging for this flag was a feature added on purpose.
  - `CHANGELOG.md:51`: "Fix hang when using `--list-themes` with an explicit pager, see #3457". When paging caused a bug, maintainers fixed the bug and kept the paging.
  - `src/bin/bat/app.rs:304-306` has a guard, with its own comment, so that `--list-themes` still pages in auto mode when stdin is a terminal or a pipe.
  - `src/bin/bat/main.rs:251-253` (`list_themes`) builds `OutputType::from_mode(config.paging_mode, …)` so the theme list goes through the pager.
- **What this PR does:** `src/bin/bat/app.rs:325-327` forces `PagingMode::Never` whenever `--list-themes` is set. That makes the guard at `app.rs:304-306` dead code. It also overrides a user's explicit `--paging=always`, which is the exact case the new test checks.
- **Concrete case:** `bat --list-themes` in an interactive terminal used to open the colored previews in `less` (QuitIfOneScreen). Now it dumps several thousand lines straight to the terminal.
- **The body's only reason is "Fixes #1618".** It doesn't explain what #3239 or #3457 got wrong. Both landed after #1618 by issue number, so #1618 is most likely already handled by the current paging behavior.
- **Fix:** close the PR, or rewrite the body to name the actual bug in today's paging. If a real bug exists, fix that path instead of disabling the pager.

**2. There's no CHANGELOG entry, though `CONTRIBUTING.md` requires one.**
- `CONTRIBUTING.md`: "Please update the changelog if your contribution contains changes regarding any of the following: - the behavior of `bat`".
- This PR changes what `bat --list-themes` does in an interactive terminal, and the diff doesn't touch `CHANGELOG.md`.
- The CHANGELOG CI check in `CONTRIBUTING.md` ("a CI workflow verifies that a suitable changelog entry is added") will fail.

**3. The change and its test were never built or run.**
- The body says so itself: "attempted cargo test … *(not runnable here: cargo toolchain is unavailable in this environment)*". The only check listed that actually ran is `git diff --check`.
- So nobody has shown that `list_themes_disables_forced_paging` (`tests/integration_tests.rs:615-628`) compiles, or that it fails on `base` and passes on HEAD.
- Nobody has run the existing tests that go through `--list-themes` with the pager either, such as the #3457 hang fix.
- **Fix:** run `cargo test --test integration_tests` and paste the result before asking for review.

I wouldn't merge this. It removes a feature the project chose on purpose, and the body gives no reason.

Lean: if paging really should never happen here, the paging code left in `list_themes` (`main.rs:251-253`) and the auto-mode guard (`app.rs:304-306`) are dead too. Keeping the forced override next to them leaves two pieces of logic that contradict each other. Deleting the override is the smaller change and the better one, which brings it back to finding 1.
