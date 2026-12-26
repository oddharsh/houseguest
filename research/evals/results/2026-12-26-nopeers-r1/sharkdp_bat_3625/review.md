Important: 3, Nit: 0, Pre-existing: 0

I would not merge this. The PR removes a feature the project added on purpose, and the body never mentions that.

**Important**

**1. Reverses a deliberate feature without saying why it was wrong**
- `src/bin/bat/app.rs:325-327` adds `if self.matches.get_flag("list-themes") { paging_mode = PagingMode::Never; }`. This turns off paging for `--list-themes` in every mode, not just `--paging=always`.
- Paging here was added on purpose:
  - `CHANGELOG.md:78` (v0.26.0 Features): "Add paging to `--list-themes`, see PR #3239 (@einfachIrgendwer0815)".
  - `CHANGELOG.md:51` (v0.26.1 Bugfixes): "Fix hang when using `--list-themes` with an explicit pager, see #3457". So maintainers have already kept this path working once.
  - The code is built for it. `src/bin/bat/main.rs:210-254` collects all output into `buf` and then writes it through `OutputType::from_mode(config.paging_mode, config.wrapping_mode, config.pager)`. That only makes sense if the listing goes through the pager.
- Concrete case: on a terminal with the default `--paging=auto`, `bat --list-themes` shows dozens of colour previews. Before this PR they open in `less` (QuitIfOneScreen). After it, they scroll past with no pager. An explicit `--paging=always` or `BAT_PAGING=always` is now silently ignored, while every other bat mode honours it.
- The body says "Fixes #1618" but doesn't say what is wrong with #3239's behaviour, and it doesn't mention #3239 or #3457 at all. A maintainer would close this as a regression unless it shows a specific failure, such as a hang or broken output with a particular pager. If such a failure exists, the fix belongs in `list_themes` or the pager setup, not in removing paging.
- Holds if: #1618 is not a maintainer-approved request to undo #3239. I can't open the issue offline.
- Basis: read (`CHANGELOG.md:51`, `CHANGELOG.md:78`, `src/bin/bat/main.rs:251-254`, `src/bin/bat/app.rs:325-327`)

**2. No CHANGELOG entry for a change in behaviour**
- `CONTRIBUTING.md:14-16`: "Please update the changelog if your contribution contains changes regarding … the behavior of `bat`". `CONTRIBUTING.md:26-28` says a CI workflow fails if the entry is missing.
- This diff changes what `bat --list-themes` does but doesn't touch `CHANGELOG.md`. The `# unreleased` section has no entry for it.
- Basis: read (`CONTRIBUTING.md:14-28`, diff file list)

**3. The drafted body contains output from the contributor's tooling, and the test was never run**
- `pr-body.md` ends with a "## AI policy sweep" section. It includes the line "**AI POLICY: NO WRITTEN RULE, BUT MAINTAINERS HAVE COMMENTED ON AI USE.** Read the comments above…", a list of files checked in other repos (eth-p/bat-extras, tinted-theming), and a quote from keith-hall on #3576. These are notes for the contributor, not text for the maintainers. Posted as-is, the body quotes a maintainer back at himself out of context and shows an automated sweep of the project.
- The Validation section admits the only new test was "not runnable here: cargo toolchain is unavailable". So no one has built or run the change, including the new `list_themes_disables_forced_paging` test (`tests/integration_tests.rs:615-628`).
- Basis: read (`pr-body.md`)

**Lean**

No lean findings. The code change is 5 lines and the test reuses the existing `mocked_pagers` helper.
