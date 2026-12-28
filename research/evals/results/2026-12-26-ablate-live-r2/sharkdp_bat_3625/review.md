Important: 2, Nit: 1, Pre-existing: 0

I wouldn't merge this. The PR switches off a feature the project added deliberately, and the body never says that feature was there.

### Important

**1. The PR reverses the paging that was deliberately added to `--list-themes`, and gives no reason for doing so.**
- `CHANGELOG.md:78` (v0.26.0 Features): "Add paging to `--list-themes`, see PR #3239 (@einfachIrgendwer0815)".
- `CHANGELOG.md:51` (v0.26.1 Bugfixes): "Fix hang when using `--list-themes` with an explicit pager, see #3457". So the project also fixed bugs in this paging path, which means it wanted to keep it.
- `src/bin/bat/main.rs:251-254`: `list_themes` buffers its output and then sends it through `OutputType::from_mode(config.paging_mode, config.wrapping_mode, config.pager)` so that it can be paged.
- `src/bin/bat/app.rs:304-306` also makes an exception for list-themes so that paging stays on: `// ignore stdin when --list-themes is used because in that case no input will be read anyways && !self.matches.get_flag("list-themes")`.

The new lines at `src/bin/bat/app.rs:325-327` force `PagingMode::Never` whenever `--list-themes` is set. Effects:
- A plain `bat --list-themes` on a terminal no longer pages its long colored previews. Before, it used `QuitIfOneScreen`.
- An explicit `--paging=always` is now silently ignored too.
- The exception at `app.rs:304-306` becomes dead code, along with the paging call in `main.rs:251-254`.

The body says "Fixes #1618" and "theme listing is never paged". It doesn't mention #3239 or #3457, and it doesn't name anything wrong with the reasoning behind #3239. A maintainer would read this as a regression of a shipped feature. If some combination really does hang or misbehave, the fix belongs in that one combination, not in removing paging altogether.

Holds if: #1618 is not a later maintainer decision to drop paging for `--list-themes`. I can't open the issue offline, but the 0.26.0 changelog entry came after #1618 was filed, which suggests #3239 was the project's answer to it.

Basis: read

**2. The changelog entry is missing.**
`CONTRIBUTING.md:14-16` says: "Please update the changelog if your contribution contains changes regarding any of the following: the behavior of `bat`". Lines 26-30 add that "a CI workflow verifies that a suitable changelog entry is added. If such an entry is missing, the workflow will fail." This PR changes how `bat --list-themes` behaves, and `CHANGELOG.md` is not in the diff, so that CI check will fail.

Basis: read

### Nit

**The new test was never run.**
The body says so honestly: "not runnable here: cargo toolchain is unavailable". The helpers it uses do exist (`tests/utils/mocked_pagers.rs:19` and `:58`). Still, nobody has shown that the test fails on `base` and passes on HEAD, and nobody ran the existing `list_themes_*` tests against the change. That should happen before any revised version goes up.

Basis: read
