**Important: 2, Nit: 0, Pre-existing: 0**

I would not merge this. It undoes a feature the project shipped on purpose, and it skips a required changelog entry.

### Important

**1. Undoes deliberate `--list-themes` paging without saying why**

- **Where:** `src/bin/bat/app.rs:325-327` forces `PagingMode::Never` whenever `--list-themes` is set. That applies to every paging mode, not just `--paging=always`.
- **Earlier decisions it reverses:**
  - `CHANGELOG.md:78` says "Add paging to `--list-themes`, see PR #3239".
  - `CHANGELOG.md:51` says "Fix hang when using `--list-themes` with an explicit pager, see #3457".
  - `src/bin/bat/main.rs:251-253` builds the theme output buffer and then sends it through `OutputType::from_mode(config.paging_mode, …)`. That call is what turns paging on.
  - `app.rs:304-306` has a comment and a special case ("ignore stdin when --list-themes is used…"). Its only job is to keep `QuitIfOneScreen` paging on for `--list-themes`.
- **What breaks:**
  - In a terminal, plain `bat --list-themes` now prints the colored preview of every bundled theme (`main.rs:224-233`) without a pager. That is hundreds of lines straight to the terminal.
  - An explicit `--paging=always` is silently ignored. The user asked for a pager and doesn't get one.
- **What's missing from the body:** It says "Fixes #1618", but it never mentions #3239 or #3457. It doesn't explain what was wrong with paging the theme list. It also leaves the now-dead stdin special case at `app.rs:305-306` in place, which shows the earlier design wasn't taken into account.
- **What would make it acceptable:** If #1618 has a narrower complaint (say, a particular pager or a case that hangs), fix that case. Don't disable paging for every mode. A maintainer who merged #3239 a few releases ago will most likely close this as a regression.
- Holds if: #1618 doesn't contain a maintainer decision that reverses #3239. I can't see the issue offline.

**2. No CHANGELOG entry for a change in behavior**

- **Where:** The diff touches only `src/bin/bat/app.rs` and `tests/integration_tests.rs`.
- **The rule:** `CONTRIBUTING.md:14-16` says "Please update the changelog if your contribution contains changes regarding … the behavior of `bat`". `CONTRIBUTING.md:27-28` adds that a CI workflow fails when the entry is missing. This PR changes how `bat --list-themes` behaves, so it needs an entry under Unreleased → Bugfixes or Features.

### Other notes (not blocking on their own)

- **The fix has never been run.** The body says `cargo test` couldn't run because there was no toolchain. The new test also only covers `--paging=always`. The bigger behavior change, the default `auto` mode in a terminal, isn't tested.
- **AI policy:** `policy.md` lists no written AI rule. It shows one maintainer comment (#3576) that engages with Copilot's suggestions in a neutral way, so I found nothing to flag there.
