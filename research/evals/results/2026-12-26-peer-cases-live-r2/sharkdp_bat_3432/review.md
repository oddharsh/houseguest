Important: 6, Nit: 3, Pre-existing: 0

I'd request changes. Nothing was run: Bash was denied, so this couldn't be built or tested. Every finding below comes from reading the code.

## Important

### Help path breaks where `--help` used to work

**1. A stale asset cache makes `bat --help` fail with exit 1.**
- `src/bin/bat/app.rs:137` (in `display_help`) calls `assets_from_cache_or_binary(false, cache_dir)?`.
- `src/bin/bat/assets.rs:22-34` checks `AssetsMetadata::load_from_folder(cache_dir)?` and `is_compatible_with(crate_version!())` *before* it looks at `use_custom_assets`. An incompatible cache returns `Err("The binary caches … are not compatible with this version of bat …")`.
- That error goes up through `App::new()?` to `main.rs:429-432`, which prints it and calls `process::exit(1)`.
- Case: a user upgrades bat while `bat cache --build` output from the old version is still on disk, then runs `bat --help` to find out what to do. Before this PR, clap printed help from inside `get_matches_from`. Now help fails.
- This goes against `app.rs:148-149`, which says help is among the "special arguments that don't require full application setup". `tests/integration_tests.rs:1328` (`help_works_with_invalid_config`) protects the same idea for config files.

Basis: read

**2. Pager errors are swallowed, so help prints nothing and exits 0.**
- `src/bin/bat/app.rs:138-140` runs `Controller::new(&help_config, &assets).run(inputs, None).ok();`.
- `Controller::run` returns `Err` when `OutputType::from_mode` fails (`src/controller.rs:77`). That covers `PagerKind::Bat` → `Err(Error::InvalidPagerValueBat)` (`src/output.rs:97-99`) and a pager command that won't parse (`src/output.rs:90`).
- Case: `BAT_PAGER=bat bat --help` or `BAT_PAGER="less 'a" bat -h` in a terminal. Nothing is printed, the exit status is 0, and there's no message.
- The peer path, `main.rs:275` → `run_controller`, sends these errors through `?` to `main.rs:429`. The tests at `tests/integration_tests.rs:1084-1089` and `:1283-1288` expect exactly those errors to show up on stderr.

Basis: read

### Help path differs from how its peers set up output

**3. Help ignores `interactive_output` when choosing paging, so it starts the pager even when stdout is a pipe or file.**
- `src/bin/bat/app.rs:120-124` picks `PagingMode::QuitIfOneScreen` whenever `use_pager` is set. `use_pager` (`app.rs:66-69`) never looks at whether stdout is a terminal.
- The peer, `src/bin/bat/app.rs:243-246`, uses `else if self.interactive_output { QuitIfOneScreen } else { Never }`.
- Case: `BAT_PAGER=builtin bat --help | grep theme`, or `BAT_PAGER=moar bat -h > help.txt`. Either one starts an interactive pager on a non-tty.
- With plain `less` this happens to work, because less passes input through when its output isn't a terminal. Any other pager in `PAGER`/`BAT_PAGER` now runs during scripted `bat --help` calls.

Basis: read

**4. Pager arguments are dropped.**
- `src/bin/bat/app.rs:126` calls `bat::config::get_pager_executable(custom_pager.as_deref())`. That function returns only `pager.bin` (`src/config.rs:113-117`).
- The result is then passed as `Config.pager` (`app.rs:131`), so `try_pager` re-parses a bare binary name as `PagerSource::Config` (`src/pager.rs:105`).
- Cases:
  - `BAT_PAGER="less -RXi --mouse" bat --help` runs `less` with bat's default `-R -F -K` flags. The user's `-X`/`--mouse` are lost.
  - `BAT_PAGER="moar -no-linenumbers"` runs `moar` with no arguments.
- The peer, `app.rs:413`, passes the raw `--pager` string (`self.matches.get_one::<String>("pager").map(|s| s.as_str())`) and leaves env resolution to `try_pager`. Doing the same here fixes this and removes the call. `get_pager_executable` is otherwise used only for bugreport display (`main.rs:286`).

Basis: read

**5. Truecolor is assumed.**
- `src/bin/bat/app.rs:133` sets `true_color: use_color`.
- The peer, `app.rs:302`, uses `is_truecolor_terminal()`, and `Colors::colored(theme, config.true_color)` (`src/printer.rs:216`) uses that flag to choose 24-bit or 8-bit escapes.
- Case: `bat --help` in a 256-color terminal without `COLORTERM=truecolor` (for example older macOS Terminal.app) gets 24-bit SGR sequences and shows wrong or garbled colors. The main path degrades correctly in that terminal.

Basis: read

**6. The theme is always the dark default: no light/dark detection, and `--theme` is ignored.**
- `help_config` (`app.rs:128-136`) leaves `theme` at `Default` (`""`). `get_theme("")` then falls back to `default_theme(ColorScheme::Dark)` (`src/assets.rs:197-205`).
- The peers detect the terminal background: `app.rs:390` uses `theme(self.theme_options())` with default `ThemePreference::Auto` (`src/theme.rs:81`), and `main.rs:213` uses `default_theme(color_scheme(detect_color_scheme)...)`.
- Case: on a light-background terminal, `bat --help` renders with the dark theme, whose foreground is near-white, so much of the text is hard to read. `bat --help --theme=GitHub` also ignores the explicit `--theme`, which unlike `BAT_THEME` is parsed even with config skipped.
- The body says "Help coloring is the same". That's only true on a dark truecolor terminal.

Basis: read

## Nits

- **`--paging=always` is treated as auto.** `app.rs:66-69` maps everything except `"never"` to `QuitIfOneScreen`, so `bat --help --paging=always` still quits on one screen. The peer at `app.rs:218-225` maps `always` to `PagingMode::Always`. Basis: read
- **Unrelated CHANGELOG churn.** `CHANGELOG.md:4-6` moves the existing `#3190` line and adds a blank line under `## Features`, neither of which this PR needs. The new entry also says "see PR #3432" with quotes, where its neighbours use the CONTRIBUTING format with backticks. Basis: read
- **`-h`/`--help` is detected with a separate raw argv scan.** `app.rs:60` checks `wild::args_os().any(|arg| arg == "--help")` alongside clap's flag parsing. So `bat -h -- --help` (a file literally named `--help`) shows long help, because the scan doesn't respect `--`. Clap tracks the flag itself, so checking index or occurrence on the matched arg avoids the second scan. Basis: argued (I didn't trace clap's handling of the args after `--`.)

## Lean
On the contributor's lines only:
- **The version flag doesn't need re-declaring.** `.disable_version_flag(true)` (`clap_app.rs:38`) plus the hand-written `version` arg (`clap_app.rs:665-671`) rebuild exactly what clap's automatic `-V/--version` already does. Only the help flag needs replacing. (−8)
- **`HelpType` can be a bool.** The enum (`app.rs:41-44`) and its match exist for a single two-way choice; passing `long: bool` to `display_help` would do. (−6)
- **Pass the pager through.** Dropping the `get_pager_executable` call and passing `custom_pager` straight through as the peer does also fixes Important #4. (−2)

Lean: -16 lines possible
