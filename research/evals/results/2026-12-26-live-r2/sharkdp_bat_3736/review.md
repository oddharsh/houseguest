Important: 3, Nit: 1, Pre-existing: 1

### Important

**A. Help gets colored when its output is piped or redirected (detection ignores stdout)**

`src/bin/bat/app.rs:201-206`: `is_mintty_terminal()` only reads environment variables: `TERM_PROGRAM == "mintty"` or whether `MSYSTEM` is set. `app.rs:117` then sets `_ => interactive_output || is_mintty`. Neither variable says anything about where stdout goes. Git Bash and MSYS2 shells export `MSYSTEM` to every child process. So in Git Bash, `bat --help > help.txt` and `bat --help | grep theme` now get `use_color = true` under the default `--color=auto`. That output is then highlighted as the `help` language with `true_color: use_color` (`app.rs:181-183`), so the file or pipe fills with ANSI escapes.

The PR's own comment at `app.rs:64-66` says the change must "NOT override interactive_output itself so that piping (bat file | grep foo) still works correctly". The new `use_color` line breaks that exact case for `--help`. It also covers MSYS2 shells running in Windows Terminal or conhost, which aren't mintty at all. A check that can't tell a terminal from a pipe can't decide `auto` color.

Holds if: Git Bash/MSYS2 export `MSYSTEM` (and mintty exports `TERM_PROGRAM=mintty`) to child processes whatever their stdout is.
Basis: read. I didn't run it on Windows. The env-only check and the OR are at `app.rs:117` and `app.rs:201-206`; the export behavior is the "Holds if" above.

**B. The body and CHANGELOG say normal file display is fixed, but the diff doesn't touch it**

- The PR body says the fix covers "`bat --help` (and regular file display)" and that "the output is still treated as interactive". The CHANGELOG line says it restores "colored output for `bat --help` and normal file display".
- The diff only changes the help-only `use_color` at `app.rs:117`.
- The file-display color decision is unchanged at `app.rs:458`: `Some("auto") => !env_no_color() && self.interactive_output`. `interactive_output` is never changed either; the PR's comment at `app.rs:65` says so on purpose.

So `bat somefile.rs` in mintty behaves exactly as before. Manual test step 4 in the body ("confirm syntax highlighting works") can't pass from this change if the premise holds. A maintainer would ask for the body and CHANGELOG to match the code, or for the fix to actually reach file display.

Basis: read (`app.rs:117`, `app.rs:458`, `app.rs:65`, `CHANGELOG.md` diff, `pr-body.md`).

**C. The root-cause claim is unverified and probably wrong for current Rust**

The body and the comment at `app.rs:62-63` say `std::io::stdout().is_terminal()` returns false under mintty "because mintty uses POSIX PTYs that Windows isatty() does not recognize." As far as I know, Rust std's Windows `IsTerminal` doesn't stop at `isatty`/`GetConsoleMode`. It falls back to a check (`msys_tty_on`) that looks for the msys/cygwin `-pty` named pipe, so it returns true for mintty PTYs.

If that's right, `interactive_output` is already true in a real mintty terminal, and `is_mintty` only changes anything when stdout is *not* a terminal. That is exactly the harmful case in A. The regression in #3034 would then have a different cause that this PR doesn't find. The body shows no run on mintty, only "232 passed" on a non-Windows build where the `#[cfg(windows)]` path compiles to `false` (`app.rs:208-211`). A maintainer would want a debug print of `is_terminal()` from an actual mintty session before accepting a workaround keyed on environment variables.

Basis: argued. I inferred std's `msys_tty_on` fallback from memory of std's Windows source; I couldn't open it offline.

### Nit

- `CONTRIBUTING.md:78` says regression tests are "strongly encouraged". No test was added. A Windows-only, env-driven check is hard to test as an integration test, but splitting the decision into a pure function of `(is_terminal, env)` would allow a unit test, including the piped case in A. Basis: read.

### Pre-existing

- The help path's `auto` branch has never checked `NO_COLOR`; the file path does (`app.rs:458`: `!env_no_color() && …`). The new `|| is_mintty` carries this gap forward, so `NO_COLOR=1 bat --help` in Git Bash is still colored. Basis: read.

I wouldn't merge this as it stands. A alone is enough to hold it, and C suggests the actual cause of #3034 hasn't been found yet.
