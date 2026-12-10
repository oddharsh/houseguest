I'd request changes on this PR. It doesn't fix what the body says it fixes, and it adds a new way to leak escape codes into pipes.

Important: 3, Nit: 2, Pre-existing: 1

### Important

**1. The fix only reaches `--help`. Normal file display is unchanged, but the body says it's fixed.**
- `src/bin/bat/app.rs:117`: `is_mintty` is only ORed into `use_color` inside the `if matches.get_flag("help")` block.
- `src/bin/bat/app.rs:458` decides color for every regular run, and the diff doesn't touch it: `Some("auto") => !env_no_color() && self.interactive_output`.
- So on mintty, if `is_terminal()` really returns false there, `bat somefile.rs` still prints plain text. Step 4 of the body's manual test ("Run `bat somefile.rs` and confirm syntax highlighting works") would fail.
- The body also says "the output is still treated as interactive" when either env var is set. The code comment at `app.rs:62-66` says the opposite: "we do NOT override interactive_output itself".
- The body, the CHANGELOG line ("restoring colored output for `bat --help` and normal file display") and the code disagree. Either change line 458 too, or cut the claims down to `--help`.

**2. Piped `--help` output now gets ANSI escape codes in any MSYS2 shell.**
- `src/bin/bat/app.rs:205` returns true whenever `MSYSTEM` is set. Every MSYS2/MINGW/UCRT/Git Bash shell sets it, and so does any child process started from one.
- It never checks stdout, so the result is the same whether stdout is a terminal, a pipe or a file.
- Example: `bat --help | grep theme` or `bat --help > help.txt` in Git Bash. `interactive_output` is false, `is_mintty` is true, so `use_color` is true (`app.rs:117`). `display_help` then sets `colored_output: true`, `true_color: true` and `language: Some("help")` (`app.rs:181-183`), and escape codes go into the pipe or file.
- `TERM_PROGRAM=mintty` has the same problem: it says which terminal emulator is in use, not whether fd 1 is attached to it.
- This contradicts the PR's own comment at `app.rs:65-66` ("so that piping (bat file | grep foo) still works correctly"). The pipe check this needs is the one `is_terminal()` already does.

**3. The stated root cause looks wrong, and the body gives no evidence for it.**
- The body says `is_terminal()` returns false on mintty "because mintty uses POSIX PTYs that Windows's `isatty()` does not recognize". The same claim is repeated at `app.rs:63` and `app.rs:198-199`.
- As far as I know, Rust's `std::io::IsTerminal` on Windows doesn't call `isatty()`. It includes a check for MSYS/Cygwin pty pipes (`msys_tty_on`, which looks for `msys-`/`cygwin-` … `-pty` in the pipe name), carried over from the `atty` crate. I couldn't confirm this against the toolchain here, since the review ran offline.
- If that's right, a real mintty pty is already detected, and #3034 has some other cause. In that case this env-var heuristic hides the real bug and still leaves the problems in #1 and #2.
- The body's own testing section shows it was never run on mintty/MSYS2 ("To manually test on a MinGW/MSYS2 terminal: …"). The 232 passing tests can't exercise a `#[cfg(windows)]` path that needs a mintty pty.
- Before merging, I'd want output from an actual mintty session showing `is_terminal()` returning false, and the reason why.

### Nits
- **`app.rs:62-66` vs `app.rs:197-199`:** the explanation of mintty/PTYs appears twice, once in the inline comment and once in the doc comment. Keep one.
- **`app.rs:202-204`:** `.map(|v| v == "mintty").unwrap_or(false)` can be `.is_some_and(|v| v == "mintty")`, which is the form `env_no_color` already uses at `app.rs:38`. The two `#[cfg]` stubs could also collapse into one function using `cfg!(windows) && …`.

### Pre-existing
- **`app.rs:114-118`:** the `--help` color decision ignores `NO_COLOR` (`env_no_color()`), while the main path checks it at `app.rs:458`. The diff doesn't make this worse, apart from the new mintty case in #2.

Lean: -6 lines possible

There's no AI policy written down. The one maintainer comment on AI use in `policy.md` (#3576) is neutral, so nothing to flag there. The CHANGELOG entry follows the format in `CONTRIBUTING.md`.
