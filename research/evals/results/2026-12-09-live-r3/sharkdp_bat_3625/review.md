Important: 3, Nit: 0, Pre-existing: 0

This PR undoes a feature the project added on purpose, so I'd close it.

**Important**

1. **It removes paging from `--list-themes`, which the project added deliberately and then fixed again later.**
   - `CHANGELOG.md:78` (v0.26.0 Features): "Add paging to `--list-themes`, see PR #3239".
   - `CHANGELOG.md:51` (v0.26.1 Bugfixes): "Fix hang when using `--list-themes` with an explicit pager, see #3457".
   - The code relies on that design in two places the diff leaves as they are:
     - `src/bin/bat/main.rs:251-254`: `list_themes` buffers its output into a `String` and only then hands it to `OutputType::from_mode(config.paging_mode, …)`. That buffer exists so the theme list can go through a pager.
     - `src/bin/bat/app.rs:304-306`: the auto branch says "ignore stdin when --list-themes is used because in that case no input will be read anyways" so that `bat --list-themes` still gets `QuitIfOneScreen` on a terminal.
   - Because `app.rs:325-327` forces `PagingMode::Never` after the match, that guard and the buffer-then-page path in `main.rs` now do nothing.
   - The concrete regression: running plain `bat --list-themes` on a TTY prints the colored previews of every theme straight to the screen, where it used to open the pager.
   - The body says "Fixes #1618" but doesn't say why the #3239 decision was wrong. In this codebase, #3239 reads as the change that addressed the request to page this output.
   - Fix: drop the PR. If the hang with an explicit pager is the real complaint, say so; #3457 already covers that case.

2. **The changelog entry is missing.**
   - `CONTRIBUTING.md` says: "Please update the changelog if your contribution contains changes regarding any of the following: - the behavior of `bat`". It also says a CI workflow fails without one.
   - This diff changes what `--paging=always --list-themes` does and does not touch `CHANGELOG.md`.

3. **The PR was never compiled or tested.**
   - `pr-body.md:11` says: "attempted cargo test … *(not runnable here: cargo toolchain is unavailable in this environment)*". The only validation listed is `git diff --check`.
   - The new test `tests/integration_tests.rs:615-629` and the `let mut paging_mode` change have never been built.
   - Nobody ran the existing paging tests for `--list-themes` either: `list_themes_with_colors` at :574 and `list_themes_to_piped_output` at :606.
   - A "Validation" section whose only real step is a whitespace check, plus "Fixes #NNNN" on an old issue, looks like automated drive-by output.

The lean pass on the contributor's lines found nothing to cut that isn't already covered by finding 1.
