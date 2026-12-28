Still reviewing: I've read the diff, CONTRIBUTING, the CHANGELOG and the `--list-themes` code paths. Here's the review.

Important: 2, Nit: 1, Pre-existing: 0

### Important

**1. Behavior regression: the PR removes a feature the maintainers added on purpose, and doesn't say why that choice was wrong**

`src/bin/bat/app.rs:325-327` now forces `PagingMode::Never` whenever `--list-themes` is set. That reverses a released feature:
- `CHANGELOG.md:78` (v0.26.0 Features): "Add paging to `--list-themes`, see PR #3239 (@einfachIrgendwer0815)".
- `CHANGELOG.md:51` (v0.26.1 Bugfixes): "Fix hang when using `--list-themes` with an explicit pager, see #3457". The maintainers fixed paging for this path a second time rather than removing it.
- The code the diff sits under was built for list-themes paging. `app.rs:305-306` says "ignore stdin when --list-themes is used because in that case no input will be read anyways" and skips the stdin check so that list-themes still gets `QuitIfOneScreen` on a terminal. `main.rs:210-254` buffers the whole listing into `buf` and sends it through `OutputType::from_mode(config.paging_mode, …)` just so it can be paged.

After this PR, that `app.rs:305-306` branch can never matter for list-themes, because the override runs right after it. The `main.rs:251-253` pager setup also always gets `Never`. Concrete case: on an interactive terminal, `bat --list-themes` printed several screens of theme previews through `less` in v0.26.x. With this PR it dumps them all to the terminal. A user who sets `--paging=always` in their config file loses paging with no warning.

The body says only "Fixes #1618". It doesn't mention #3239 or #3457, and it gives no reason why the paging feature was a mistake. A maintainer who merged #3239 would hold this until the PR names what is wrong with that decision. Issue #1618 predates #3239 by a lot, so it may well have been settled by #3239 itself. If the actual problem is narrower (for example, one pager or one flag combination misbehaving), the fix should target that case and not turn paging off for everyone.

Basis: read (CHANGELOG.md:51,78; app.rs:290-327; main.rs:210-254). The claim that #1618 is older or already settled is argued, since I can't open the issue offline.

**2. No CHANGELOG entry, which CONTRIBUTING requires for behavior changes and which CI checks**

`CONTRIBUTING.md` says: "Please update the changelog if your contribution contains changes regarding any of the following: the behavior of `bat` …" and "a CI workflow verifies that a suitable changelog entry is added. If such an entry is missing, the workflow will fail." The diff only touches `src/bin/bat/app.rs` and `tests/integration_tests.rs`, and this change alters user-visible behavior. CI will go red.

Basis: read (CONTRIBUTING.md; diff.patch file list).

### Nit

- The body's Validation section says the new test was never run ("cargo toolchain is unavailable"). Neither the fix nor the new `#[serial]` test in `tests/integration_tests.rs:615-628` has been run. Before asking for review, at least run `cargo test --test integration_tests list_themes` and the existing `list_themes_*` tests. Basis: read (pr-body.md).

No AI-policy text in the body is aimed at the reviewer. The policy sweep found no written AI rule. One maintainer comment (#3576) treats Copilot suggestions neutrally, so nothing here conflicts with policy.

I would not merge this as written.
