Writing up the review now. The key evidence is in the changelog: `--list-themes` gained paging on purpose in v0.26.0, and this PR turns that off.

Important: 2, Nit: 0, Pre-existing: 0

### Important

**1. Turns off a feature the maintainers added on purpose (`--list-themes` paging), with no reason given**
- `src/bin/bat/app.rs:325-327` now forces `PagingMode::Never` whenever `--list-themes` is set. `CHANGELOG.md:78` (v0.26.0, Features) says: "Add paging to `--list-themes`, see PR #3239". `CHANGELOG.md:51` (v0.26.1) then fixed a bug in that same feature: "Fix hang when using `--list-themes` with an explicit pager, see #3457". The paging code in `src/bin/bat/main.rs:251-254` (`OutputType::from_mode(config.paging_mode, …)`) exists only to page the themes list. So the maintainers built paging for this list and then repaired it in a later release. This PR switches it off for every user and the body doesn't mention #3239 at all.
- **Concrete case:** `bat --list-themes` in an interactive terminal. Before, it opened the pager (`--paging=auto`, a tty, no stdin input). Now it dumps every theme preview straight to the terminal, which is the behavior #3239 replaced.
- **Concrete case:** `bat --paging=always --list-themes` or `BAT_PAGER=… bat --paging=always --list-themes`. The user explicitly asked for paging and is now silently ignored. The new test `tests/integration_tests.rs:617` locks in this override of an explicit flag.
- **Dead code left behind:** the comment and check at `src/bin/bat/app.rs:305-306` ("ignore stdin when --list-themes is used because in that case no input will be read anyways") are there so `--list-themes` gets paged correctly. They can no longer change the result, and the diff leaves them in place.
- "Fixes #1618" points to an issue older than #3239. If #1618 asked to stop paging the list, #3239 later decided the other way. If it reports a specific bug, such as a hang or a broken pager, the fix belongs on that bug and not on paging as a whole. The body needs to name the actual problem and explain why #3239's decision was wrong. Otherwise I'd close this PR.

**2. No CHANGELOG entry for a behavior change**
- `CONTRIBUTING.md:14-16` says: "Please update the changelog if your contribution contains changes regarding any of the following: the behavior of `bat` …". `CONTRIBUTING.md:27-28` says a CI workflow fails PRs that are missing the entry. The diff doesn't touch `CHANGELOG.md`, and this PR changes user-visible paging behavior.

### Other notes (not findings)
- The body's Validation section says the new test was never run ("cargo toolchain is unavailable"). That's honestly disclosed. It still means the only evidence offered is `git diff --check`.

I wouldn't merge this as it stands.
