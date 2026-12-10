Important: 4, Nit: 1, Pre-existing: 0

I'd close this. It removes paging from `--list-themes`, which the project added on purpose and has fixed since. The body never says what was wrong with that choice.

## Important

**1. It undoes paging the project chose to add for `--list-themes`.**
- `CHANGELOG.md:78` says: "Add paging to `--list-themes`, see PR #3239 (@einfachIrgendwer0815)".
- `CHANGELOG.md:51` says: "Fix hang when using `--list-themes` with an explicit pager, see #3457". So maintainers have also fixed bugs in this paging since adding it.
- `src/bin/bat/main.rs:251-253` builds the theme list into a buffer and then sends it through `OutputType::from_mode(config.paging_mode, …)`. That code only exists so the list can be paged.
- `src/bin/bat/app.rs:304-306` makes stdin not block paging when `--list-themes` is set ("ignore stdin when --list-themes is used…"). That only makes sense if paging is wanted.
- The diff's forced `PagingMode::Never` at `app.rs:325-327` overrides all of this. It even overrides an explicit `--paging=always` or `BAT_PAGING=always`.
- The body only says "Fixes #1618" and never explains what was wrong with #3239. Its peer `--list-languages` still pages (`main.rs:399`, `PagingMode::QuitIfOneScreen`), so the two list commands would now behave differently.
- Holds if: #1618 doesn't contain a maintainer decision to stop paging `--list-themes`. I can't check this offline. #3239 landed after #1618 was filed, which suggests #1618 may be the very issue #3239 fixed, not a request to undo it.

**2. A user's explicit `--paging=always` is now silently ignored.**
- Paging mode comes from the flag, `BAT_PAGING`, or the config file. Every other path in `app.rs:290-323` respects `always`. The only exception is when a later `-pp` cancels it, and that is documented in `doc/long-help.txt:32`.
- With this PR, running `bat --list-themes --paging=always` never pages, and no help text or doc says so.
- The new test `tests/integration_tests.rs:617-628` locks in this override as the expected behavior.

**3. No CHANGELOG entry.**
- `CONTRIBUTING.md` says: "Please update the changelog if your contribution contains changes regarding any of the following: - the behavior of `bat`". This PR changes behavior and doesn't touch `CHANGELOG.md`, so the changelog CI check will fail.

**4. Nothing was built or run.**
- The body's "Validation" section says: "attempted cargo test … *(not runnable here: cargo toolchain is unavailable)*".
- The only thing actually checked was `git diff --check`. Neither the new test nor the existing `list_themes_*` tests were run against this change.
- The PR goes up with untested code, and "Fixes #1618" was never checked against a running binary.

## Nit

**`app.rs:305-306` is now dead code, and the diff leaves its comment in place.** The new override at `app.rs:325` always sets `Never` when `--list-themes` is set. So the `&& !self.matches.get_flag("list-themes")` guard and its comment ("ignore stdin when --list-themes is used…") can no longer change anything. If the change somehow survived point 1, those lines should be deleted. Otherwise a reader will think `--list-themes` still pages in auto mode.

Lean: -2 lines possible (the dead guard at `app.rs:305-306`). The bigger cut is the whole PR, since the behavior it removes is intended.
