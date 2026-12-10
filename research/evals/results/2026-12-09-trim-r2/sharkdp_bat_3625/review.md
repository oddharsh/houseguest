Important: 2, Nit: 1, Pre-existing: 0

I would not merge this. It undoes a feature the project added on purpose, and it gives no reason for doing so.

## Important

### Removes the deliberate paging of `--list-themes` without saying why

**`src/bin/bat/app.rs:325-327`** sets `paging_mode = PagingMode::Never` whenever `--list-themes` is passed. That cancels behavior the maintainers built and then fixed:

- **The feature was added on purpose.** `CHANGELOG.md:78` says: "Add paging to `--list-themes`, see PR #3239". The code behind it is `src/bin/bat/main.rs:251-253`. `list_themes` collects every theme preview into a buffer and writes it through `OutputType::from_mode(config.paging_mode, …, config.pager)`, so the list goes through the pager when `config.paging_mode` asks for it.
- **They kept working on it.** `CHANGELOG.md:51` says: "Fix hang when using `--list-themes` with an explicit pager, see #3457". That fix only makes sense if `--list-themes` combined with a pager is meant to work.
- **A comment in the touched function assumes it.** `app.rs:305-306` says "ignore stdin when --list-themes is used because in that case no input will be read anyways" and skips the stdin check in auto mode. Its only job is to let `--list-themes` get `QuitIfOneScreen` paging. The PR leaves that branch in place but makes it dead, which shows the change ignores the existing design.

**What goes wrong:** run `bat --list-themes` in an interactive terminal. On base, the colored previews of every theme, which run to thousands of lines, open in `less` with quit-if-one-screen. With this PR they all dump straight to the terminal. Even an explicit `bat --paging=always --list-themes`, or `BAT_PAGING=always`, is now silently overridden. The PR's own test (`tests/integration_tests.rs:617-628`) asserts exactly that.

**What the body leaves out:** it says only "Fixes #1618" and "force PagingMode::Never … so theme listing is never paged". It never mentions #3239 or #3457, and it doesn't explain why the current paging is wrong. I couldn't read #1618 offline. It may well be the original request to page `--list-themes`, which #3239 resolved; if so, this PR does the reverse of what the issue asks. Either way, the PR changes intended behavior without naming the mistake it is correcting.

If a narrower bug exists, the fix should target that case and leave the rest alone. For example, if `--paging=always` misbehaves when output is piped, fix that case specifically rather than turning paging off for everyone.

### Missing CHANGELOG entry for a behavior change

The diff does not touch `CHANGELOG.md`. `CONTRIBUTING.md:14-16` says: "Please update the changelog if your contribution contains changes regarding any of the following: the behavior of `bat`". `CONTRIBUTING.md:27-28` adds that CI checks for the entry and fails without one. Changing whether `--list-themes` uses a pager is a user-visible behavior change, so the changelog check will fail on this PR.

## Nit

- **The new test was never run.** The body says: "attempted cargo test … *(not runnable here: cargo toolchain is unavailable in this environment)*". The only validation listed is `git diff --check`, so it's unknown whether `list_themes_disables_forced_paging` compiles or passes. The test uses the mocked-pager helpers and `#[serial]`, which are easy to get slightly wrong.

Lean: -2 lines possible. If some form of this change does land, the `&& !self.matches.get_flag("list-themes")` guard and its comment at `app.rs:305-306` become unreachable and should be deleted along with it.
