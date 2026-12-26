Important: 4, Nit: 4, Pre-existing: 0

I couldn't run anything: Bash was denied for `cargo test`, so I never compiled the PR or ran its tests. Every finding comes from reading the code.

## Important

### Class A: `display_help` rebuilds bat's config by hand and gets it wrong in several places (`src/bin/bat/app.rs:62-136`)

The normal output path builds its `Config` in `App::config` (`app.rs:301-413`). The help path skips that and builds a separate `Config` with `..Default::default()`, which drops several behaviours users rely on.

**A1. `NO_COLOR` is ignored, so `--help` output gets colored where it didn't before.** `app.rs:70-74`:
```rust
let use_color = match matches.get_one::<String>("color")... {
    Some("always") => true, Some("never") => false,
    _ => interactive_output, // auto: use color if interactive
};
```
The normal path is `Some("auto") => !env_no_color() && self.interactive_output` (`app.rs:355`). Before this PR, clap printed the help and was built with `ColorChoice::Never` whenever `env_no_color()` was set (`clap_app.rs:24-28`). Case: `NO_COLOR=1 bat --help` in a terminal. Before, the help was plain. Now it's syntax-highlighted. `-f/--force-colorization` is also ignored here (`app.rs:351`), so `bat -f --help | less -R` is plain.
Basis: read

**A2. `true_color: use_color` sends 24-bit escape codes to terminals that can't show them.** `app.rs:133` turns true color on whenever color is on. Everywhere else bat uses `true_color: is_truecolor_terminal()` (`app.rs:302`), which checks `COLORTERM` (`app.rs:31-35`). Case: `bat --help` in a 256-color terminal without `COLORTERM=truecolor`, such as macOS Terminal.app. It gets `38;2;r;g;b` sequences where bat would normally fall back to 8-bit colors, so the help colors come out wrong.
Basis: read

**A3. The theme is never set, so help always uses the dark default theme.** It ignores `--theme`, `BAT_THEME`, and light-background detection. The help `Config` leaves `theme` at `String::new()`. `HighlightingAssets::get_theme("")` falls through to `self.fallback_theme.unwrap_or_else(|| default_theme(ColorScheme::Dark))` (`src/assets.rs:197-203`). The bin never calls `set_fallback_theme`: the only reference is its definition at `assets.rs:87`. The normal path uses `theme(self.theme_options())` (`app.rs:390`). Case: on a light-background terminal, `bat --help` prints Monokai Extended (dark) colors, while `bat file` there would pick the light default. `bat --theme=GitHub --help` also ignores the flag.
Basis: read

**A4. Pager arguments from `--pager` and `BAT_PAGER` are dropped.** `app.rs:126` passes `bat::config::get_pager_executable(custom_pager.as_deref())` as `Config.pager`. That function returns only `pager.bin` (`src/config.rs:113-118`). The normal path passes the raw string (`app.rs:413`). `try_pager` then re-parses the bare binary name with `PagerSource::Config` and empty args, so bat adds its own `-R -F -K` (`src/output.rs:124-135`). Case: `BAT_PAGER="less -RX" bat --help` runs `less -R -F -K …` and loses `-X`. `--pager="moar --no-linenumbers" --help` runs plain `moar`. The fix is to pass `custom_pager.as_deref()` straight through, as `app.rs:413` does. That also removes a line.
Basis: read

### Class B: `--help` can now fail, or print nothing, where it used to always work

**B1. A stale asset cache makes `bat --help` exit with an error.** `app.rs:137-138` calls `assets_from_cache_or_binary(false, cache_dir)?` before printing anything. That function returns `Err` when the cache metadata doesn't match this version (`src/bin/bat/assets.rs:22-35`: "The binary caches … are not compatible with this version of bat"). Before this PR, clap printed help while parsing, before any assets were loaded. Case: a user upgrades bat while an old `bat cache --build` cache is still on disk, then runs `bat --help` to find out what to do. They get the error instead of the help. Those are the users most likely to reach for `--help`. The comment at `app.rs:148-149` says help is one of the special arguments "that don't require full application setup", and this change contradicts it.
Basis: read

**B2. Controller errors are swallowed, so `--help` can print nothing and still exit 0.** `app.rs:140-142`: `Controller::new(&help_config, &assets).run(inputs, None).ok();` and then `std::process::exit(0)` at `app.rs:86`. `Controller::run` propagates `OutputType::from_mode(...)?` (`src/controller.rs:77`), and `try_pager` returns `Err(Error::InvalidPagerValueBat)` when the pager is bat itself (`src/output.rs:97-99`, with `PagerKind::Bat` from `src/pager.rs:58-66`). Case: `BAT_PAGER=bat bat --help` or `bat --pager=bat --help` prints empty output with status 0. The normal path reports that error. The help path should report it too, either with `?` or through the existing `default_error_handler`, rather than `.ok()`.
Basis: read

## Nits

- **The help path ignores most of bat's paging rules** (`app.rs:66-69`). `--paging=always` gives `QuitIfOneScreen`. `-pp`, which disables paging on the normal path (`app.rs:229`), is ignored. Paging also isn't turned off when stdout isn't a terminal (`app.rs:243-246`), so `bat --help | head` with `BAT_PAGER=builtin` hands a pipe to the built-in pager. `--list-languages` already does the last of these (`main.rs:394-398`), so I wouldn't block on it. Basis: argued (I inferred, without running it, how minus behaves on a non-tty stdout.)
- **`CHANGELOG.md` has unrelated churn.** The diff moves the existing `windows/ARM64` entry below a new blank line. Only the `#3432` line belongs in this PR. Basis: read
- **The PR body says "Help coloring is the same." That isn't accurate.** The old output used clap's own styles. The new output strips them (`render_help().to_string()`) and re-highlights with the `help` (cmd-help) syntax and the default theme. The screenshot shows the new look, so the body should say the coloring changed. Basis: read
- **The new tests don't cover any of the cases above.** None of them checks `NO_COLOR`, a stale cache, or a pager error, and none pins plain output when stdout isn't a terminal. The existing `short_help`/`long_help` expect-file tests are what would catch a change in the help text's `-h`/`-V` lines. I couldn't run them. Basis: read

## Lean

- `HelpType` (`app.rs:41-44`) is a two-variant enum used once. Passing a `long: bool` computed from `args_os().any(...)` removes the enum and the match (about 6 lines).
- `get_pager_executable` (`app.rs:126`) goes away with the A4 fix (1 line).
- `.map(|s| s.to_string())` at `app.rs:77` can be `.cloned()`.

Lean: -7 lines possible

I wouldn't merge this yet. Classes A and B are behaviour regressions in `bat --help`, the most-used entry point. Most of them disappear if the help path builds its `Config` through `App::config` (or the same helpers) instead of rebuilding it by hand, and loads assets in a way that can't block help from printing.
