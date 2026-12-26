Important: 4, Nit: 1, Pre-existing: 0

I'd close this. It turns off a feature the project added on purpose, and nobody ever ran the new test.

## Important

**1. It reverses behaviour the project chose on purpose, and the body doesn't say why.**
- `CHANGELOG.md:78` says "Add paging to `--list-themes`, see PR #3239".
- `CHANGELOG.md:51` says "Fix hang when using `--list-themes` with an explicit pager, see #3457". So maintainers have worked on paging for this listing twice, and both times they kept it and fixed it.
- `src/bin/bat/main.rs:251-253` (`list_themes`) builds its output from `config.paging_mode` through `OutputType::from_mode` for exactly this reason.
- The new block at `src/bin/bat/app.rs:325-327` sets `PagingMode::Never` every time `--list-themes` is set. That removes paging in all three cases:
  - an explicit `--paging=always`, which is what the new test checks;
  - the default auto mode on an interactive terminal, which used to give `QuitIfOneScreen` (`app.rs:316-317`). This is the main use case #3239 added. A user running `bat --list-themes` in a terminal now gets the whole preview (one highlighted sample per theme) dumped with no pager;
  - `BAT_PAGING` and config-file settings.
- The body says "Fixes #1618". It doesn't mention #3239 or #3457, and it doesn't name anything that was wrong in the reasoning behind #3239. #1618 is older than #3239, so it was most likely already handled by #3239. If someone really wants "never page the theme list", that needs a maintainer decision first, not a one-line override.

**2. The override leaves an existing `list-themes` special case as dead code, and the body doesn't mention it.**
- `src/bin/bat/app.rs:305-306`: "ignore stdin when --list-themes is used because in that case no input will be read anyways" exists only so `--list-themes` can still reach `QuitIfOneScreen` in auto mode. With the unconditional `Never` at `:325`, that branch can no longer affect the result.
- `main.rs:251-252` still builds a pager-capable `OutputType` that can now only ever be `Never`.
- Instances of the class (paging plumbing for list-themes left in place but unreachable): `app.rs:305-306`, `main.rs:251-252`. A change that really meant "never page" would remove these. That it doesn't suggests the author didn't see that paging here was deliberate.

**3. The new test was never run, and the body admits it.**
- `pr-body.md:11`: "attempted cargo test ... *(not runnable here: cargo toolchain is unavailable in this environment)*". The only validation listed is `git diff --check`.
- So there's no evidence the test fails on the base and passes on HEAD.
- The test also locks in the reversal from finding 1. Its name and assertion (`--paging=always` must not invoke the pager, `tests/integration_tests.rs:617-627`) contradict #3239's documented behaviour.

**4. There's no CHANGELOG entry.**
- CONTRIBUTING.md, "Add an entry to the changelog", says: "Please update the changelog if your contribution contains changes regarding any of the following: – the behavior of `bat`".
- This PR changes user-visible paging behaviour and doesn't touch `CHANGELOG.md`. The changelog CI check will fail.

## Nit
- `app.rs:290` makes `paging_mode` `mut` just so it can be overwritten afterwards. If this change were wanted at all, it belongs as one arm in front of the `match` (or as a guard inside it), so the paging decision stays in one place. In practice this goes away with finding 1.

Lean: -3 lines possible. Dropping the override and its `mut` puts back the base behaviour, which is the right result here.
