Important: 2, Nit: 0, Pre-existing: 0

I'd close this PR. It undoes a feature the maintainers added on purpose, and the body doesn't say so.

### Important

**Undoes the deliberate paging feature for `--list-themes` without addressing it**

- `src/bin/bat/app.rs:325-327` sets `paging_mode = PagingMode::Never` whenever `list-themes` is given. That cancels shipped behavior. `CHANGELOG.md:78` says "Add paging to `--list-themes`, see PR #3239", and `CHANGELOG.md:51` says "Fix hang when using `--list-themes` with an explicit pager, see #3457". So the maintainers added paging for this listing and then kept fixing it.
- The code still relies on it. `src/bin/bat/main.rs:251-253` sends the theme list through `OutputType::from_mode(config.paging_mode, …)` on purpose. The comment at `app.rs:305` ("ignore stdin when --list-themes is used because in that case no input will be read anyways") was written so `--list-themes` could still page in auto mode.
- Concrete case: running `bat --list-themes` in an interactive terminal used to give `QuitIfOneScreen`, so the long colored list of theme previews opened in `less`. With this PR it dumps every preview straight to the terminal.
- It also ignores an explicit choice. `bat --paging=always --list-themes` now never pages, even though the user asked for paging, and the new test locks that in.
- The body only says "Fixes #1618" and never mentions #3239 or #3457. That issue predates #3239, which made the opposite decision. To be accepted, the body would need to explain why #3239 was wrong. Otherwise the fix should be narrower and target whatever #1618 still reproduces on current `master`.

**Missing CHANGELOG entry, which CONTRIBUTING requires and CI checks**

- `CONTRIBUTING.md:14-16` says: "Please update the changelog if your contribution contains changes regarding … the behavior of `bat`". `CONTRIBUTING.md:27-28` adds that a CI workflow fails when the entry is missing.
- The diff changes user-visible paging behavior and touches only `src/bin/bat/app.rs` and `tests/integration_tests.rs`. Nothing is added under the "unreleased" section of `CHANGELOG.md`.

### Other notes (not findings)

- The new test was never run. The body says so ("cargo toolchain is unavailable"), so this is disclosed, but nothing has executed either the change or the test.
- If the override stays, the `&& !self.matches.get_flag("list-themes")` check at `app.rs:305-306` becomes dead code. Any `list-themes` run that reaches it is set to `Never` afterwards anyway. Fixing the first finding makes this moot.

Lean: -2 lines possible
