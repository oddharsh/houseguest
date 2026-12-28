Important: 3, Nit: 0, Pre-existing: 0

## Important

### Undoes a shipped feature without saying why

**1. The PR turns off paging for `--list-themes`, which bat added on purpose in v0.26.0 and then fixed again in v0.26.1.** The PR doesn't mention either change.

- `src/bin/bat/app.rs:325-327` (new) sets `PagingMode::Never` every time `--list-themes` is set, whatever `--paging` says.
- `CHANGELOG.md:78` (v0.26.0, Features): "Add paging to `--list-themes`, see PR #3239 (@einfachIrgendwer0815)".
- `CHANGELOG.md:51` (v0.26.1, Bugfixes): "Fix hang when using `--list-themes` with an explicit pager, see #3457 (@abhinavcool42)". That fix only matters if list-themes output is meant to go through a pager.
- `src/bin/bat/app.rs:305-306` (existing code the PR leaves in place) has a carve-out for this case: "ignore stdin when --list-themes is used because in that case no input will be read anyways". It exists so that `--list-themes` still pages in auto mode. After this PR the override at :325 always wins, so this carve-out can never take effect.
- `src/bin/bat/main.rs:251-253` (`list_themes`) still sends its output through `OutputType::from_mode(config.paging_mode, ..., config.pager)`. That routing is the #3239 feature, and the PR now always feeds it `Never`.

Concrete case: on an interactive terminal, `bat --list-themes` shows the long colored previews in `less` on base. On HEAD it dumps all of them straight to the terminal. The same happens to a user who passes `--paging=always` or sets `--paging=always` in their config: the flag is now silently ignored for this one subcommand.

The body says "theme listing is never paged" and "Fixes #1618". It never explains what was wrong with the decision in #3239. A maintainer would close this or ask for that reason, given that a contributor's feature and a follow-up bugfix both shipped in the last two releases.

Holds if: issue #1618 doesn't contain a later maintainer decision to undo #3239. I couldn't read the issue offline, and nothing in the repo or its history mentions #1618.

Basis: read

### House rules not followed

**2. No CHANGELOG entry.** `CONTRIBUTING.md`, "Add an entry to the changelog", says: "Please update the changelog if your contribution contains changes regarding any of the following: the behavior of `bat`". It also says: "For PRs, a CI workflow verifies that a suitable changelog entry is added. If such an entry is missing, the workflow will fail." This PR changes how `bat --list-themes` behaves, and `git diff base...HEAD --stat` shows only `src/bin/bat/app.rs` and `tests/integration_tests.rs`, so the changelog CI check will fail.

Basis: read

**3. The new test was never run or compiled, and the body says so.** The body states: "attempted cargo test ... *(not runnable here: cargo toolchain is unavailable in this environment)*". The test (`tests/integration_tests.rs:615-628`) is `#[serial]` and uses `mocked_pagers` with `BAT_PAGER`. Whether it passes depends on how `mocked_pagers::from` and the pager setup behave on each platform in CI, including Windows. So the PR asks the maintainer to do the only verification it has.

There's a second gap. The test only checks `--paging=always`. Nothing checks that the auto-mode path at `app.rs:305-306` still behaves as intended, and that's exactly the path this change makes unreachable.

Basis: read. I didn't run the test either, so I'm not claiming it fails, only that no one has run it.

## Lean

If the behavior change were wanted, the smallest version would also delete the now-dead `&& !self.matches.get_flag("list-themes")` carve-out at `app.rs:305-306`, instead of keeping it and overriding it afterwards. On the merits, though, the leaner change here is no change: the feature is working as intended.

Lean: -2 lines possible

I would not merge this. It reverses a recently shipped, deliberate feature without a stated reason, has no changelog entry, and hasn't been tested.
