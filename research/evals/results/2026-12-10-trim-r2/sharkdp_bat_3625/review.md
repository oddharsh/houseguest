I would not merge this PR. Two problems block it: it removes `--list-themes` paging that maintainers added on purpose, and it has no changelog entry.

Important: 2, Nit: 1, Pre-existing: 0

## Important

**Removes a feature maintainers added on purpose, without explaining why**

- `src/bin/bat/app.rs:325-327` sets `paging_mode = PagingMode::Never` whenever `--list-themes` is given, no matter what paging setting was chosen.
- Maintainers deliberately added paging to this output:
  - `CHANGELOG.md:78`: "Add paging to `--list-themes`, see PR #3239".
  - `CHANGELOG.md:51`: "Fix hang when using `--list-themes` with an explicit pager, see #3457".
  - `src/bin/bat/main.rs:251-254`: `list_themes` collects the whole listing into a buffer so it can send it through `OutputType::from_mode(config.paging_mode, …)`. That buffer exists only to support the pager.
  - The comment at `app.rs:305-306` makes sure `--list-themes` still gets `QuitIfOneScreen` when stdin is piped. That keeps paging on; it doesn't turn it off.
- The concrete case: in an interactive terminal, plain `bat --list-themes` prints a colored preview of every theme, which is hundreds of lines. Today it opens in the pager (`QuitIfOneScreen`). After this PR it scrolls straight past.
- The PR also overrides an explicit `--paging=always` and any `pager`/`BAT_PAGER` setting. No other mode does that: `-pp` only beats `--paging=always` when it comes later on the command line (`app.rs:292-293`).
- The body only says "Fixes #1618". It never mentions #3239 or #3457, and never says why the intended behavior is wrong.
- It also leaves the `!self.matches.get_flag("list-themes")` check at `app.rs:305-306` as dead code, because its result is now always overwritten.
- If the real bug is narrower, for example the pager hanging or misbehaving in some setup, the fix should target that case and not drop paging for everyone.
- Holds if: issue #1618 doesn't actually ask maintainers to remove paging from `--list-themes` in every mode. #3239 was merged after #1618 was filed, which suggests it doesn't.

**No CHANGELOG entry, which CI checks for**

- `CONTRIBUTING.md:14-16` asks for a changelog entry for any change to "the behavior of `bat`".
- `CONTRIBUTING.md:26-30` says a CI workflow fails when that entry is missing.
- The diff doesn't touch `CHANGELOG.md`.

## Nit

- **The new test never ran.** The body says `cargo test … list_themes_disables_forced_paging` was "not runnable here". So the test (`tests/integration_tests.rs:615-628`) and the whole build are unverified. The body is upfront about this, but a maintainer would still expect at least one local `cargo test` run before review.
