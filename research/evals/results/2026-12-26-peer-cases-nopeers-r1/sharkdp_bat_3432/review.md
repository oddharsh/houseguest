Important: 3, Nit: 3, Pre-existing: 0

I'd request changes. The help path builds its own `Config` and skips the checks that `App::config` already does. Help also now depends on the user's asset cache, and the pager call throws away its errors.

## Important

### 1. The help output skips the color, pager and terminal checks that `App::config` makes

All of these come from `display_help` building a `Config` by hand (`src/bin/bat/app.rs:59-136`) instead of reusing `App::config` (`app.rs:202-360`). The likely fix for all four: handle `help` in `main.rs` the way `list-languages` is handled (`main.rs:391-399`), using the `config` that `App::config` already built.

- **`NO_COLOR` is ignored.** `app.rs:73-76` reads `_ => interactive_output, // auto: use color if interactive`. Every other auto-color decision also checks `NO_COLOR`: `app.rs:355` has `Some("auto") => !env_no_color() && self.interactive_output`, and before this PR clap's own help coloring did the same (`clap_app.rs:24`, `if interactive_output && !crate::app::env_no_color()`). So `NO_COLOR=1 bat --help` in a terminal used to print plain text and now prints syntax-highlighted escape codes. Basis: read

- **A pager starts even when stdout isn't a terminal.** `use_pager` (`app.rs:68-71`) is `true` unless `--paging=never` or `--no-paging` is given, and it never checks `interactive_output`. So `bat --help | grep pager` or `bat --help > out.txt` goes through `OutputType::try_pager` (`src/output.rs:72-73`), which spawns `less` or whatever `BAT_PAGER`/`PAGER` names. bat's normal path never pages non-interactive output (`app.rs:243-246`: `} else if self.interactive_output { QuitIfOneScreen } else { PagingMode::Never }`). Plain `less -F` mostly passes piped output through unchanged; other pagers (`BAT_PAGER=builtin`, `most`, custom commands) differ. Basis: argued (that step is inferred from pager behavior, not run). The fact that a pager process is spawned is read.

- **24-bit color is forced.** `app.rs:133` has `true_color: use_color`. Everywhere else bat uses `true_color: is_truecolor_terminal()` (`app.rs:302`), which checks `COLORTERM` (`app.rs:31-35`). On a terminal without truecolor support and without `COLORTERM=truecolor` (e.g. macOS Terminal.app), help now prints 24-bit escape codes that the terminal shows in the wrong colors. Basis: read

- **The theme is ignored.** `help_config` sets no `theme`, so it uses `Config::default()`'s empty theme, and `HighlightingAssets::get_theme` (`src/assets.rs:197-205`) falls back to `default_theme(ColorScheme::Dark)`. `matches()` also skips the config file and the env-var arguments for `-h`/`--help` (`app.rs:150-168`). Users on a light terminal or with a `BAT_THEME` set now get help in the default dark theme. The body says "Help coloring is the same", which isn't true for them. Basis: read

### 2. `bat --help` now fails when the user's asset cache doesn't match the binary version

`app.rs:138-139` calls `assets_from_cache_or_binary(false, cache_dir)?`. That function checks cache metadata no matter what `use_custom_assets` is (`src/bin/bat/assets.rs:22-35`), and returns an error when the cache isn't compatible with this version of bat ("The binary caches … are not compatible with this version of bat"). The `?` passes that error up, so after upgrading bat with an old `bat cache --build` cache still present, `bat -h` and `bat --help` print an error instead of help.

This also goes against the comment in the same file, `app.rs:148-149`: "skip config file processing for special arguments that don't require full application setup (help, version, diagnostic)". Help now needs asset loading. At minimum, fall back to plain clap output if the assets fail to load. Basis: read

### 3. Pager errors are swallowed and bat exits 0 with no output

`app.rs:140-142` runs `Controller::new(&help_config, &assets).run(inputs, None).ok();` and then `std::process::exit(0)`.

A concrete case: `BAT_PAGER=bat bat --help`, or `bat --pager=bat --help`. Here `get_pager` keeps `PagerKind::Bat` for `BAT_PAGER` and `--pager` (`src/pager.rs:122-124`), and `try_pager` returns `Err(Error::InvalidPagerValueBat)` (`src/output.rs:97-99`). The `.ok()` drops that error, so the user sees nothing and gets exit status 0.

`main.rs` normally prints controller errors and returns a failure status. Return the `Result` here instead of calling `.ok()`. Basis: read

## Nits

- **`--paging=always` is treated as auto** (`app.rs:68-71`, `app.rs:119-123`): `Some("always")` falls into `_`, which gives `QuitIfOneScreen`. So `bat --help --paging=always` quits on short output, unlike `app.rs:218-225`. Basis: read
- **`--help` no longer short-circuits parsing.** It was clap's `ArgAction::Help` and is now `ArgAction::SetTrue` (`clap_app.rs:657-663`). So `bat --help --bogus` now gives an "unexpected argument" error instead of help. Basis: argued (based on clap's documented handling of `ArgAction::Help`; not run).
- **A maintainer's changelog line was moved.** `CHANGELOG.md:4-6` moves the existing `windows/ARM64` entry below a blank line it didn't need to touch. Keep the diff to the one new line. Basis: read

## Lean

- `display_help`, `HelpType`, and the hand-built `use_pager` / `use_color` / `custom_pager` (`app.rs:41-44`, `59-136`) redo logic that `App::config` already has. Reusing that `Config` (as in Important 1) removes about 50 lines and fixes Important 1 at the same time.
- `.map(|s| s.to_string())` (`app.rs:78`) can be `.cloned()`.

Lean: -45 lines possible
