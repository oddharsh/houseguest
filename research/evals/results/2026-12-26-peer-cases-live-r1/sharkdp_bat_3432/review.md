Important: 4, Nit: 3, Pre-existing: 0

I'd request changes. The idea is fine, but `display_help` builds its own `Config` by hand instead of reusing what `App::config` already does. That breaks four things that work today: `NO_COLOR`, the user's theme, pager arguments, and help when the asset cache is stale.

## Important

### Class A: The help `Config` skips settings its peer `App::config` applies

**A1. `NO_COLOR` is ignored, so `NO_COLOR=1 bat --help` in a terminal now prints colors.** `src/bin/bat/app.rs:70-74` sets `use_color` from `--color`, falling back to `interactive_output`. Its peers both check `env_no_color()`:
- `app.rs:355`: `Some("auto") => !env_no_color() && self.interactive_output`
- `clap_app.rs:24`: `if interactive_output && !crate::app::env_no_color()`

That second line is what kept clap's own help plain under `NO_COLOR` before this PR. Same input, before and after: base prints plain text, HEAD prints ANSI escapes. Basis: read

**A2. `true_color: use_color` (`app.rs:133`) sends 24-bit escapes to every colored terminal.** The peer `app.rs:302` uses `true_color: is_truecolor_terminal()`, which checks `COLORTERM` (`app.rs:31-35`). Case: `bat --help` in a terminal with `COLORTERM` unset gets `38;2;r;g;b` sequences, where the main path would use 8-bit colors. Holds if: the terminal can't render 24-bit color (for example macOS Terminal.app). Basis: argued (how the terminal renders them is inferred)

**A3. No theme is set, so help always uses the dark default and ignores `--theme`, `BAT_THEME` and light-terminal detection.** `..Default::default()` leaves `theme` empty. `src/assets.rs:197-203` then falls back to `default_theme(ColorScheme::Dark)`. The peer `app.rs:390` uses `theme: theme(self.theme_options()).to_string()`. Case: a user on a light terminal with `BAT_THEME=GitHub` gets help in Monokai Extended's dark-background colors. Basis: read

**A4. Pager arguments are dropped, and an env pager is reclassified as a config pager.** `app.rs:126` calls `bat::config::get_pager_executable(...)`, which per `src/config.rs:113-118` returns only `pager.bin`. That bare binary name is then passed as `Config::pager`. `src/pager.rs:105` then treats it as `PagerSource::Config`. The peer `app.rs:413` passes the full `--pager` string and lets `get_pager` read `BAT_PAGER`/`PAGER` itself. Two cases:
- `BAT_PAGER="vim -R -"`: help runs plain `vim` with no `-R -`.
- `PAGER="less -S"`: becomes bare `less`.

Holds if: the user's pager needs its arguments to read stdin (true of `vim -`). Basis: read for the dropped arguments; argued for the effect on vim.

**A5. The pager starts even when stdout is not a terminal.** `app.rs:66-69` sets `use_pager` from `--paging`/`-P` only, and `app.rs:120-124` maps that to `QuitIfOneScreen`. The peer `app.rs:243-247` returns `PagingMode::Never` when `!self.interactive_output`. Case: `bat --help | grep theme` now spawns the pager into a pipe. Related: `--paging=always` is quietly downgraded to `QuitIfOneScreen` (`app.rs:66-69`). Holds if: the configured pager doesn't pass input straight through when its stdout isn't a TTY (`less` does). Basis: read for spawning the pager; argued for what breaks.

### Class B: Help can now fail or come out blank

**B1. A stale asset cache makes `--help` exit with an error.** `app.rs:139` calls `assets_from_cache_or_binary(false, cache_dir)?`. `src/bin/bat/assets.rs:22-35` returns `Err("The binary caches ... are not compatible with this version of bat ...")` whenever `metadata.yaml` comes from another version, whatever `use_custom_assets` is. Case: a user upgrades bat without running `bat cache --build`, then runs `bat --help`. Before, clap printed help. Now they get the cache error and exit code 1, at exactly the moment they're looking for help. `matches()` deliberately skips config for `-h`/`--help` (`app.rs:148-155`) so that help can't fail like this. This change brings that failure back. Basis: read

**B2. `Controller::run(...).ok()` (`app.rs:140-142`) swallows every error, so help can print nothing and still exit 0.** `Controller::run_with_error_handler` returns the error from `OutputType::from_mode(...)?` (`src/controller.rs:77`). For `PagerKind::Bat` that error is `Error::InvalidPagerValueBat` (`src/output.rs:97-98`). Case: `bat --pager=bat --help` or `BAT_PAGER=bat bat --help`:
1. `get_pager` resolves the kind to `Bat` (`src/pager.rs:66`). Its fallback to less applies only to `PAGER` (`pager.rs:116-124`).
2. `run` returns `Err`.
3. `.ok()` drops it, and `std::process::exit(0)` follows.

The user sees empty output with exit status 0. The peer path in `main.rs` returns the error so it gets reported. Basis: read

## Nits

- **N1.** `CHANGELOG.md` moves the existing `#3190` entry and its blank line. That churn is unrelated to the PR and would conflict with other changelog PRs. Basis: read
- **N2.** No test checks that help actually goes through a pager. The pager tests in the same file (`tests/integration_tests.rs:947`, `:978`) use `mocked_pagers` with `--paging=always`. A `bat --help` test with `BAT_PAGER=<mocked echo pager-output>` would cover the feature this PR is named for. The three tests added only cover `--paging=never`. Basis: read
- **N3 (lean).** `disable_version_flag(true)` plus a hand-made `version` arg (`clap_app.rs:38`, `:665-670`) rebuilds what clap already provides. Disabling only the help flag leaves clap's automatic `-V/--version` in place. The `HelpType` enum (`app.rs:41-44`) exists only to pass a bool's worth of information to one private function. Passing `bool` or the rendered `String` would remove it. Basis: argued (that clap keeps the same `-h`/`-V` order in `doc/*-help.txt` without the hand-made version arg is inferred, not run)

Lean: -13 lines possible
