Important: 4, Nit: 3, Pre-existing: 0

**I wouldn't merge this yet.** The help output now goes through a pager and gets syntax highlighting, but the new path ignores settings that every other output path in bat honors.

## Important

### Class 1: the help path rebuilds paging, color and theme settings and leaves out what the peer code checks

**1. The user's paging setting from the config file or `BAT_PAGING` is ignored for `-h`/`--help`.** `src/bin/bat/app.rs:66-69` decides `use_pager` from `matches.get_one("paging")` and `no-paging`. But `matches` comes from `Self::matches()`. Whenever `-h` or `--help` appears, that function sets `should_skip_config` (`app.rs:150-155`) and builds args from an empty vec (`app.rs:166-168`: "don't even try to load env vars"). So neither the config file nor `get_args_from_env_vars()` contributes anything, and that is what turns `BAT_PAGING` into `--paging` (`src/bin/bat/config.rs:146`). Before this PR that didn't matter, because help never paged.
- Case: a user with `--paging=never` in `~/.config/bat/config`, or `BAT_PAGING=never`, runs `bat --help` in a terminal. The long help is taller than one screen, so `less` opens anyway.
- The same skip drops a `--pager` set in the config file.
- Fix: honor these sources on the help path. At minimum, stop skipping env vars and config once help itself depends on them.

Basis: read

**2. `NO_COLOR` is ignored, so `NO_COLOR=1 bat --help` in a terminal prints colored output.** `app.rs:71-75` maps `auto` to plain `interactive_output`.
- Its peer, `app.rs:355`, uses `Some("auto") => !env_no_color() && self.interactive_output`.
- `clap_app.rs:24-28` also forces `ColorChoice::Never` under `NO_COLOR`, which is why `--help` respected `NO_COLOR` before this PR.

This is a regression. Separately, `app.rs:133` sets `true_color: use_color`, where the peer at `app.rs:302` uses `is_truecolor_terminal()`. On a 256-color terminal, help would emit 24-bit escapes.

Basis: read

**3. Help is highlighted with a fixed dark theme, whatever the user's theme or terminal background.** `display_help` leaves `theme` at `Config::default()`, which is the empty string (`src/config.rs:80`). `HighlightingAssets::get_theme("")` falls back to `default_theme(ColorScheme::Dark)` (`src/assets.rs:197-204`). `BAT_THEME` and `--theme` can't help either, because they're dropped by the same skip described in finding 1.
- Case: a user on a light-background terminal with `BAT_THEME=GitHub` gets Monokai Extended help.
- Before this PR, clap printed help with plain bold and underline, which works on any background.
- The body says "Help coloring is the same", and that isn't true for this user.

Basis: read

**4. Pager arguments are thrown away.** `app.rs:126` calls `bat::config::get_pager_executable(custom_pager)`, which returns only `pager.bin` (`src/config.rs:113-117`). That bare binary name is then passed as `Config.pager`.
- The peer at `app.rs:413` passes the full `--pager` string, and `output.rs:89-90` parses it.
- Case: `BAT_PAGER="less -RX"` or `--pager "moar --no-linenumbers"`. Help runs `less` with bat's default `-R -F -K` flags, or runs `moar` with no flags at all.
- Fix: pass `custom_pager.as_deref()` straight through and drop the `get_pager_executable` call.

Basis: read

### Class 2: errors are swallowed and help disappears

**5. `Controller::run(...).ok()` at `app.rs:140-142` discards every error, then the code exits 0 having printed nothing.**
- Case: `BAT_PAGER="mismatched-quotes 'a" bat --help`.
  - `get_pager_executable` swallows the parse error and returns `None`.
  - `try_pager` calls `pager::get_pager(None)`, which reads `BAT_PAGER` again and fails with "Could not parse pager command." (`output.rs:89-90`).
  - `controller.rs:77` propagates that with `?`, and `.ok()` drops it.
  - The user sees no help, no error, and exit status 0.
- `--pager=bat --help` goes the same way, through `Error::InvalidPagerValueBat` at `output.rs:97-98`.
- Peers return the error to `main` through `run_controller` (`main.rs:274-280`), and the existing test around `tests/integration_tests.rs:700` expects that error to be reported.
- Before this PR, clap printed help in both cases.

Basis: read

## Nits

- **Conflicting flags now block help.** `help` is now a plain `SetTrue` arg (`clap_app.rs:657-664`), so clap validates conflicts before help is shown. `bat -A -l rust --help` now fails with the `show-all`/`language` conflict error (`clap_app.rs:58`) instead of printing help. `-pp` and `--paging=always` aren't honored either: `always` becomes `QuitIfOneScreen`, while the peer at `app.rs:217-230` handles both. Basis: argued (I read the conflict and the arg definitions but didn't run clap to confirm the order of validation).
- **The new tests never exercise paging.** All three tests pass `--paging=never`, so the feature itself is untested. The peer pager tests use `BAT_PAGER="echo pager-output"` (around `tests/integration_tests.rs:543`). One test like that for `--help` would catch findings 1, 4 and 5. Basis: read
- **Unrelated CHANGELOG churn.** The diff moves the existing windows/ARM64 line and its blank line. Also, the new entry quotes `'-h'` where its neighbors use backticks. Basis: read

## Lean

- `clap_app.rs:38` (`.disable_version_flag(true)`) and `clap_app.rs:665-670` re-create clap's built-in `-V/--version` flag unchanged. `disable_help_flag` doesn't require disabling the version flag, so these 7 lines can go.
- Larger option: handle help in `main.rs` next to `--list-languages` and reuse `app.config(...)` for paging, color, theme and pager. That would replace most of `display_help` and the hand-built logic at `app.rs:66-77`, and would fix findings 1–4 by using the peer logic instead of copying it.

Lean: -7 lines possible
