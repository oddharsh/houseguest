Important: 3, Nit: 2, Pre-existing: 1

I'd request changes. The detection rests on an environment variable that says what shell you're in, not where stdout goes. It also changes only the `--help` path, while the body and CHANGELOG say it fixes normal file display too.

## Important

**1. Colour now goes into pipes and files under MSYS2 / Git Bash.** `src/bin/bat/app.rs:117` is now `_ => interactive_output || is_mintty`.
- `is_mintty_terminal()` (`app.rs:201-206`) returns true whenever `MSYSTEM` or `TERM_PROGRAM=mintty` is set.
- Every process started from an MSYS2 or Git Bash shell inherits these variables, whether or not stdout is a terminal.
- So in Git Bash, `bat --help > help.txt` or `bat -h | grep theme` now writes ANSI escapes and the `help` syntax highlighting into the file or pipe. Before this change, `interactive_output` was false there and the output was plain.
- The comment at `app.rs:62-66` says "we do NOT override interactive_output itself so that piping (bat file | grep foo) still works correctly". But piping help is exactly the case this line breaks.
- `MSYSTEM` is also set when an MSYS2 shell runs inside Windows Terminal or ConEmu, which have nothing to do with mintty.
- The two variables tell you the environment, not where stdout points. A fix has to inspect the stdout handle.

**2. The premise may be wrong: Rust's `is_terminal()` already detects msys/cygwin PTYs.**
- Since Rust 1.70, std's Windows `is_terminal` (`std/src/sys/pal/windows/io.rs`, `handle_is_console` → `msys_tty_on`) checks the stdout pipe name for the `msys-`/`cygwin-` … `-pty` pattern. It returns true for a mintty PTY.
- That means the body's root-cause sentence ("`is_terminal()` returns `false` because mintty uses POSIX PTYs that Windows's `isatty()` does not recognize") describes the old libc `isatty`, not the call bat makes.
- The body shows no output from an actual mintty run proving that `is_terminal()` returns false. Its manual steps are listed as "to manually test", not as results.
- If std already returns true, #3034 has some other cause (paging, `less`, or ConPTY interaction), and this patch only adds the pipe regression from finding 1.
- Holds if: bat's MSRV/toolchain includes the std `msys_tty_on` check, and the reporter's mintty session exposes an msys PTY pipe on stdout.

**3. The body and CHANGELOG claim more than the code does.** There are three overclaims:
- `pr-body.md:7` and CHANGELOG line 25 say the change restores colour for "regular file display" / "normal file display", and testing step 4 says "`bat somefile.rs` and confirm syntax highlighting works". But `is_mintty` is only read in the help branch (`app.rs:117`). The normal path, `colored_output` at `app.rs:458` (`!env_no_color() && self.interactive_output`), is untouched. So file display on a system where `is_terminal()` is false stays uncoloured.
- `pr-body.md:16` says "the output is still treated as interactive". The code comment at `app.rs:65` says the opposite, and the code agrees with the comment.
- "Verified all existing tests pass (232 passed)" was presumably run on a non-Windows host. There, `is_mintty_terminal()` is the `#[cfg(not(windows))]` stub returning false, so none of the new logic ran. No test covers the change.

## Nit

**1. Lean (about -6 lines).** The two `cfg` functions (`app.rs:197-211`) can be one:
```rust
cfg!(windows) && (std::env::var_os("TERM_PROGRAM").is_some_and(|v| v == "mintty") || std::env::var_os("MSYSTEM").is_some())
```
`.map(|v| v == "mintty").unwrap_or(false)` is `is_some_and`. Also, `let is_mintty` at `app.rs:67` runs on every invocation but is only used inside `if matches.get_flag("help")`. Move it into that branch, or inline the call at line 117.

**2. Comment drift.** The comment at `app.rs:62-66` explains the env-var hack for `--color=auto` in general. In fact it only applies to help rendering, so it misleads the next reader about scope.

## Pre-existing

**1. Help ignores `NO_COLOR`.** The help branch's auto case (`app.rs:117`, base: `_ => interactive_output`) doesn't check `env_no_color()`, while its peer at `app.rs:458` does. So `NO_COLOR=1 bat --help` in a terminal is coloured. This predates the PR. The PR widens it slightly, since `NO_COLOR=1` in Git Bash now also colours piped help.

Lean: -6 lines possible
