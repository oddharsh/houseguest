Important: 2, Nit: 1, Pre-existing: 0

I'd close this PR. It removes a feature the project added on purpose, and the body never says why that feature was a mistake.

## Important

**This undoes deliberate behavior without saying what's wrong with it**

- `src/bin/bat/app.rs:325-327`: the new block sets `paging_mode = PagingMode::Never` whenever `--list-themes` is given. That overrides every paging setting, including the default `auto` on an interactive terminal.
  - `CHANGELOG.md:78` (v0.26.0, Features) says: "Add paging to `--list-themes`, see PR #3239". The project chose to page this output.
  - `CHANGELOG.md:51` (v0.26.1, Bugfixes) says: "Fix hang when using `--list-themes` with an explicit pager, see #3457". The maintainers kept paging and fixed it, rather than turning it off.
  - The base code already treats `--list-themes` as something to page. `app.rs:305-306` carries the comment "ignore stdin when --list-themes is used because in that case no input will be read anyways" and skips the stdin check, so `--list-themes` still gets `QuitIfOneScreen` on a terminal.
  - Concrete case: in an interactive terminal, `bat --list-themes` (no flags, no config) now dumps every theme preview straight to the terminal. On base it opens in `less`. Even a user who sets `--paging=always` or `BAT_PAGER` can't get paging back.
  - The body says "Fixes #1618" and "so theme listing is never paged". It doesn't name a bug in #3239 or #3457. Without a factual reason the paging feature was wrong, a maintainer has no grounds to revert a feature they merged and then patched. If #1618 is about one specific problem (a hang, or a pager that ignores `--paging`), the fix belongs in that code path, not in a blanket `Never`.
- The new test, `tests/integration_tests.rs:615-629` (`list_themes_disables_forced_paging`), locks this reversal in. It asserts that `--paging=always --list-themes` must not use the pager, which is the opposite of what an explicit `--paging=always` asks for everywhere else in `app.rs:291-297`.

**CHANGELOG entry missing**

- `CONTRIBUTING.md:14-16` says to "update the changelog if your contribution contains changes regarding … the behavior of `bat`". This PR changes behavior and touches nothing in `CHANGELOG.md`. `.github/workflows/require-changelog-for-PRs.yml` will fail on it.

## Nit

- The validation section says the new test was never run ("cargo toolchain is unavailable"). Nothing in the PR shows the test compiles or passes. That's worth saying more plainly than an italic aside, since it's the only evidence offered for the change.

Lean: -19 lines possible. The whole diff (the `mut` plus override in `app.rs` and the new test) should go. If paging `--list-themes` really needs a fix, it should target the specific failure rather than turn paging off.

Not mergeable as it stands.
