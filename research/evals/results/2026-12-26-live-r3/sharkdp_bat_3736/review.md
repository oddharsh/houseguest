Important: 3, Nit: 1, Pre-existing: 1

I'd ask for changes before merging this.

## Important

### A. The fix doesn't do what the PR says it does

**1. Normal file display isn't changed, but the body and CHANGELOG say it is.** `src/bin/bat/app.rs:117`

The body says "When either is present and `is_terminal()` returns false, the output is still treated as interactive." Its manual test step 4 says "Run `bat somefile.rs` and confirm syntax highlighting works." The CHANGELOG line says it restores "colored output for `bat --help` and normal file display."

The diff only adds `is_mintty` to the `--help` branch at `app.rs:117`. Normal display still decides color at `app.rs:458`, `Some("auto") => !env_no_color() && self.interactive_output`, and `interactive_output` is still the plain `is_terminal()` result from `app.rs:60`. The new comment at `app.rs:65` even says "we do NOT override interactive_output itself."

Case: on mintty, if `is_terminal()` returns false as the PR assumes, `bat somefile.rs` still prints without color. So step 4 would fail, and the CHANGELOG entry is wrong. Either change both paths or narrow the body and CHANGELOG to `--help` only.

Basis: read

### B. Color is turned on by environment, not by checking the output stream

**2. `--help` writes ANSI escapes into pipes and files in any MSYS2 or Git Bash shell.** `src/bin/bat/app.rs:117`, `app.rs:197-206`

`is_mintty_terminal()` returns true whenever `MSYSTEM` is set or `TERM_PROGRAM=mintty`. It never looks at stdout. Every MSYS2 shell sets `MSYSTEM`, and child processes inherit both variables, whether the output goes to a terminal or not.

Case: in Git Bash, `bat --help > help.txt` or `bat --help | grep theme` now gets `use_color = true`. `display_help` then sets `colored_output`, `true_color` and `language: Some("help")` (`app.rs:178-180`), so the file or pipe receives escape codes. Before this change, `use_color` was false in that case.

The comment at `app.rs:64-66` names the piping case ("so that piping (bat file | grep foo) still works correctly") but only protects `interactive_output`. The help output's color is exactly what gets piped.

Holds if: Windows builds can't tell a pipe from a mintty PTY, so "not a terminal" covers real pipes too. That is the PR's own premise.

Basis: argued (that MSYS2 shells set `MSYSTEM` for redirected children is from outside knowledge, not from the repo)

**3. The stated root cause is probably wrong.** `src/bin/bat/app.rs:62-63`, `app.rs:197-199`, PR body

The PR says `is_terminal()` returns false on mintty "because mintty uses POSIX PTYs that Windows isatty() does not recognize." I believe Rust std's `IsTerminal` on Windows doesn't rely on `isatty()` alone. It also checks the handle's pipe name for msys or cygwin `-pty` (the `msys_tty_on` logic inherited from `atty`). If so, `is_terminal()` already returns true on mintty, issue #3034 has some other cause, and this patch mainly adds finding 2's escapes-in-pipes behavior.

Nothing in the PR shows it was run on mintty: the only evidence is "232 passed" on the existing tests, which have no Windows or mintty coverage, and the manual steps are written as instructions, not results. A maintainer would want `is_terminal()` reported from an actual mintty session before accepting the premise.

Holds if: the std version bat builds with includes the msys PTY name check in Windows `is_terminal`. I tried to confirm this in the local toolchain source, but the search timed out and my shell command was denied, so I couldn't open it.

Basis: argued

## Nit

- `CHANGELOG.md:25`: the entry starts with "Closes #3034, see #3736". The CONTRIBUTING format is `- Short description …, see #123 (@user)`, and it also makes the "normal file display" claim from finding 1.

  Basis: read

## Pre-existing

- The `--help` auto-color branch (`app.rs:117`, formerly just `interactive_output`) ignores `NO_COLOR`, while its peers check it: `app.rs:458` uses `!env_no_color() && …` and `clap_app.rs:22` uses `interactive_output && !crate::app::env_no_color()`. The new `|| is_mintty` carries this into MSYS2 shells where `is_terminal()` is false, so `NO_COLOR=1 bat --help` now prints color there. If finding 2 is fixed by tying color to the real stream, this goes back to how it was before.

  Basis: read
