Important: 3, Nit: 1, Pre-existing: 1

I wouldn't merge this. The code is built on a premise that the Rust standard library contradicts. In practice its only effect is to put ANSI escapes into `bat --help` output that is piped or redirected inside MSYS2 shells. Also, the body and CHANGELOG describe a fix that the diff doesn't contain.

### Important

**1. Wrong premise: `is_terminal()` already detects mintty, so the new branch only fires when output is not a terminal**

- `src/bin/bat/app.rs:62-67` and `:197-206`: the comment and the body say that under mintty "is_terminal() returns false because mintty uses POSIX PTYs that Windows isatty() does not recognize."
- Rust's std does not call `isatty`. In its Windows `is_terminal`, `handle_is_console` first tries `GetConsoleMode`. When that fails it falls back to `msys_tty_on(handle)` (`library/std/src/sys/io/is_terminal/windows.rs:21-22`). That function returns true when the pipe name starts with `msys-` or `cygwin-` and contains `-pty` (`:67-69`). This is exactly mintty's PTY.
- So on a real mintty terminal, `interactive_output` at `app.rs:60` is already true. The new `|| is_mintty` at `app.rs:117` only changes anything when `interactive_output` is false, meaning stdout is a pipe or a file.
- **Concrete case:** in Git Bash, `bat --help | grep theme` or `bat --help > help.txt` used to produce plain text. With this PR it produces syntax-highlighted ANSI output, because `MSYSTEM` is always set in those shells (`app.rs:205`).
- That contradicts the PR's own comment: "we do NOT override interactive_output itself so that piping (bat file | grep foo) still works correctly."
- It also means the root cause of #3034 is still unknown. A maintainer would ask what actually makes `interactive_output` false in the reporter's setup. One possibility is an old MSYS2 runtime whose pipe names don't match `msys-*-pty`. Another is winpty. The body names no such factual error.
- Basis: argued. I read the std source in the local nightly toolchain. I inferred that the same fallback exists in this repo's MSRV, `rust-version = "1.88"` (`Cargo.toml:14`), because the fallback dates from when `IsTerminal` was stabilized. I didn't open the 1.88 source. Holds if: the 1.88 std `is_terminal` on Windows includes the `msys_tty_on` fallback.

**2. The new color check skips the `NO_COLOR` check that its peers run**

- The new path is `app.rs:117`: `_ => interactive_output || is_mintty`.
- Peers that decide "auto" color both gate on `NO_COLOR`:
  - `app.rs:458`: `Some("auto") => !env_no_color() && self.interactive_output`
  - `clap_app.rs:22`: `if interactive_output && !crate::app::env_no_color()`
- **Concrete case:** in an MSYS2 shell with `NO_COLOR=1`, `bat --help | cat` now emits color. Before, the `is_mintty` term didn't exist, so this produced none.
- The help branch already ignored `NO_COLOR` when output went to a terminal (see Pre-existing below). This PR makes that worse by also reaching the piped case.
- Basis: read.

**3. The body and CHANGELOG claim a fix the diff doesn't contain**

- `pr-body.md` says "When either is present and `is_terminal()` returns false, the output is still treated as interactive." It also lists "Run `bat somefile.rs` and confirm syntax highlighting works" as a test step.
- `CHANGELOG.md` says "restoring colored output for `bat --help` and normal file display."
- In the diff, `is_mintty` is used only in the help branch (`app.rs:117`).
  - `App { interactive_output, .. }` at `app.rs:136-140` is unchanged.
  - The normal-file path still uses `!env_no_color() && self.interactive_output` (`app.rs:458`), and `loop_through` still uses `self.interactive_output` (`app.rs:463`).
  - So if mintty really did make `is_terminal()` false, `bat somefile.rs` would still be uncolored.
- The body describes behavior the code doesn't have. The listed manual tests also could not all pass as written.
- The only testing claimed is "232 passed" on the existing suite. That suite runs on non-Windows, where `is_mintty_terminal()` is `false` (`app.rs:208-211`). Nothing exercised the change.
- Basis: read.

### Nit

- `app.rs:202-204`: `.map(|v| v == "mintty").unwrap_or(false)` could be written as `.is_some_and(|v| v == "mintty")`, the form `env_no_color` already uses at `app.rs:38`. Basis: read.

### Pre-existing

- The help branch's "auto" case (`app.rs:117`, previously `_ => interactive_output`) never checked `NO_COLOR`, unlike `app.rs:458` and `clap_app.rs:22`. On base, `NO_COLOR=1 bat --help` in a terminal was colored. Basis: read.

Lean: -16 lines possible. If finding 1 holds, `is_mintty_terminal` (both cfg variants), its call, the comment block and the `|| is_mintty` term can all go.
