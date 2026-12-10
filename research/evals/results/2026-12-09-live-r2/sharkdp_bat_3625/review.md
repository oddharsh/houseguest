Important: 3, Nit: 1, Pre-existing: 0

### Important

**1. The PR undoes paging for `--list-themes`, which the project added on purpose, and the body never says why that choice was wrong.**
- `src/bin/bat/app.rs:325-327` now forces `PagingMode::Never` whenever `--list-themes` is set.
- `CHANGELOG.md:78` records that paging was added deliberately: "Add paging to `--list-themes`, see PR #3239".
- `CHANGELOG.md:51` shows a later bug in that paging was fixed rather than removed: "Fix hang when using `--list-themes` with an explicit pager, see #3457".
- `main.rs:196-257` (`list_themes`) still collects all output into `buf` and then sends it through `OutputType::from_mode(config.paging_mode, …)`. That code exists only to page the listing, and after this change it always gets `Never`.
- The body says "Fixes #1618". #1618 is a much older number than #3239 and #3457, and the body doesn't say what that issue reports or why two later maintainer-merged changes got it wrong.
- What breaks: an interactive `bat --list-themes` in a terminal used to open in `less` (QuitIfOneScreen). Now about 40 themes with previews scroll past unpaged.
- The PR also overrides an explicit user request. `bat --paging=always --list-themes`, or `--paging=always` set in the config file, is now silently ignored. Every other `--paging=always` path in the codebase honors it (`app.rs:291-297`).
- The PR needs to point to a maintainer decision that reverses #3239, or it should be closed.

**2. The change leaves the earlier `--list-themes` paging fix as dead code without touching it.**
- `src/bin/bat/app.rs:305-306` excludes `--list-themes` from the stdin check, with the comment "ignore stdin when --list-themes is used because in that case no input will be read anyways". That is the #3457 fix, which keeps paging working for this flag.
- The new block at `:325` overwrites the result two branches later, so this branch and its comment can no longer change anything.
- That conflict is the clearest sign the change is a reversal and not a bug fix. If the reversal were wanted, the clean form would be to delete the `:305-306` special case and handle `--list-themes` in one place.

**3. No changelog entry, and the test was never run.**
- `CONTRIBUTING.md` says: "Please update the changelog if your contribution contains changes regarding any of the following: - the behavior of `bat`". It also notes: "a CI workflow verifies that a suitable changelog entry is added. If such an entry is missing, the workflow will fail."
- This PR changes behavior and doesn't touch `CHANGELOG.md`.
- The body's validation section admits the new test was never run: "attempted cargo test … not runnable here: cargo toolchain is unavailable". So both the code and the test are unverified, including whether `mocked_pagers::from("echo pager-output")` actually reaches the pager on this code path.

### Nit

**4. The validation section reads as machine-written.**
- "attempted cargo test --test integration_tests list_themes_disables_forced_paging *(not runnable here: cargo toolchain is unavailable in this environment)*" is tooling output, not a contributor's check.
- `git diff --check` isn't validation for a behavior change.

Wouldn't merge. I'd close this as reverting #3239 and #3457 unless the author can show a maintainer agreeing that `--list-themes` should never page.

Lean: -0 lines possible. The diff is small; the problem is what it does, not how much code it adds.
