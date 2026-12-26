I'd request changes on this PR: I found 5 Important issues, 3 Nits and no Pre-existing ones. I couldn't build or run anything here (Bash was limited to read-only), so every finding comes from reading the code.

Important: 5, Nit: 3, Pre-existing: 0

## Important

### Class A: help is lost or broken in setups where plain `bat --help` used to work

**A1. Pager errors are swallowed, so `bat --help` prints nothing and exits 0.**
`src/bin/bat/app.rs:140-142` runs `Controller::new(&help_config, &assets).run(inputs, None).ok();` and then `std::process::exit(0)` (`app.rs:86`). The pager is set up inside `run` (`src/controller.rs:77`, `OutputType::from_mode(...)?`) before any output, so a pager error returns before anything is printed, and `.ok()` drops it.
- Case 1: `BAT_PAGER=bat bat --help`. `PagerKind::from_bin` returns `Bat` when the pager stem matches the running binary (`src/pager.rs:58-66`). Then `src/output.rs:97-98` returns `Err(Error::InvalidPagerValueBat)`. Result: empty stdout, exit 0, no error shown.
- Case 2: `BAT_PAGER="mismatched-quotes 'a" bat --help`. `get_pager` fails in `shell_words::split` (`src/pager.rs:111`), and `output.rs:90` maps that to `"Could not parse pager command."`. It is swallowed the same way.

Before this PR, clap printed help in both cases. At minimum the error should go to stderr with a non-zero exit, as `main.rs:429-432` does.
Basis: read

**A2. A stale asset cache now makes `--help` fail.**
`app.rs:138-139` calls `assets_from_cache_or_binary(false, cache_dir)?`. Its version check runs even when `use_custom_assets` is false: `src/bin/bat/assets.rs:22-35` returns `Err("The binary caches ... are not compatible with this version of bat ...")`. That error travels up through `App::new` to `main.rs:429-432`, which exits 1.
- Case: a user with an old `bat cache --build` upgrades bat and runs `bat --help`. They get the cache error and no help.

This also goes against the comment on the touched function `matches()` (`app.rs:148-149`): "special arguments that don't require full application setup (help, version, diagnostic)". `-h`/`--help` now needs asset loading.
Basis: read

**A3. The pager's arguments are dropped.**
`app.rs:126` sets `pager = bat::config::get_pager_executable(custom_pager.as_deref())`, and that function returns only `pager.bin` (`src/config.rs:113-118`, `.map(|pager| pager.bin)`). The bare binary name is then passed as `Config.pager`. `try_pager` re-parses it as `PagerSource::Config` with no args.
- Case: `BAT_PAGER="less -RFX"` or `--pager="less --mouse"`. Help runs plain `less` with bat's defaults, and `-X`/`--mouse` are lost.
- Worse case: `BAT_PAGER="sh -c 'less -R'"` becomes `sh` reading the help text on stdin as a script.

The normal path passes the raw string (`app.rs:413`: `pager: self.matches.get_one::<String>("pager").map(|s| s.as_str())`) and lets `try_pager` resolve env and args. The help path should do the same: `pager: custom_pager.as_deref()`. That fix also deletes `app.rs:126`.
Basis: read

### Class B: the help path drops checks the main path already makes

**B1. A pager is started even when stdout isn't a terminal.**
`app.rs:67-70` sets `use_pager = !no-paging` unless `--paging=never`, with no check on `interactive_output`. `app.rs:118-122` then maps that to `PagingMode::QuitIfOneScreen`. `OutputType::from_mode` (`src/output.rs:72-74`) starts the pager whatever stdout is.

The main path only pages when interactive: `app.rs:243-247` (`else if self.interactive_output { QuitIfOneScreen } else { Never }`).
- Case: `bat --help | grep theme` or `bat --help > out.txt` now pipe through `less` (or `$BAT_PAGER`).
- With `BAT_PAGER=builtin`, the minus pager is started on a non-tty.

Also, `--paging=always` gets the same `QuitIfOneScreen` mode as `auto`.
Basis: argued. The code steps are read; what minus and non-`less` pagers do on a non-tty stdout was not checked.

**B2. `NO_COLOR` is ignored for help output.**
`app.rs:72-76`: `_ => interactive_output, // auto`. The main path is `Some("auto") => !env_no_color() && self.interactive_output` (`app.rs:355`). Before this PR, clap's help colouring respected it too: `clap_app.rs:24`, `if interactive_output && !crate::app::env_no_color()`.
- Case: `NO_COLOR=1 bat --help` in a terminal now prints ANSI-highlighted help, which it didn't before.
- `-f/--force-colorization` (`app.rs:351`) is also ignored.

Basis: read

## Nits

- **Unrelated CHANGELOG change** (`CHANGELOG.md:4-6`): the diff moves the existing `#3190` entry below a new blank line. That churn has nothing to do with this PR. Basis: read
- **Body claim doesn't match the code.** The body says "Help coloring is the same". But `cmd.render_help().to_string()` (`app.rs:115-116`) gives clap's text without its styling, and colour now comes from the `cmd-help` syntax (`language: Some("help")`) with bat's default theme. The user's `--theme`/`BAT_THEME` is also ignored, since config and env are skipped for `-h` (`app.rs:163-168`). It's a different look, which may be fine, but the body should say so. Basis: read
- **Tests don't cover the feature.** All three new tests (`tests/integration_tests.rs:520-556`) pass `--paging=never`, so nothing tests the pager path the PR adds. A test like the existing `BAT_PAGER="echo pager-output"` ones, plus a `NO_COLOR` case, would cover it. Basis: read

## Lean

- **Drop `app.rs:126`** and pass `custom_pager.as_deref()` straight through. This is the A3 fix. −1 line.
- **Drop the version-flag change.** `.disable_version_flag(true)` plus the re-added `version` arg (`clap_app.rs:38`, `clap_app.rs:665-671`) rebuild clap's built-in `-V/--version` unchanged: same flags, same "Print version" text. Only the help flag needed replacing. −8 lines. Basis: argued. I assumed clap's auto-version arg keeps the same position in `doc/short-help.txt`/`doc/long-help.txt`, but didn't run those tests to confirm.

Lean: -9 lines possible
