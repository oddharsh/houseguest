Important: 4, Nit: 2, Pre-existing: 0

I'd request changes. The PR doesn't do what its body and changelog say, and its new check can't tell a terminal from a pipe. No review guide applies: the repo has no `REVIEW.md`, no reviewer prompt under `.github`, and no `AGENTS.md`/`CLAUDE.md`.

## Important

**1. The body and changelog claim a fix for normal file display that the diff doesn't make.**
- **The claims:**
  - `pr-body.md:7` says the change fixes "`bat --help` (and regular file display)".
  - `pr-body.md:16` says "the output is still treated as interactive".
  - `CHANGELOG.md:9` says "restoring colored output for `bat --help` and normal file display".
- **What the code does:** `is_mintty` is only read in the `--help` branch (`src/bin/bat/app.rs:117`). Normal output still decides color at `src/bin/bat/app.rs:458` with `Some("auto") => !env_no_color() && self.interactive_output`, and that line is unchanged.
- **The PR contradicts itself:** its own comment at `app.rs:65` says "we do NOT override interactive_output itself".
- **Result:** in mintty, `bat foo.rs` behaves exactly as it did at base. The body's manual step 4 ("Run `bat somefile.rs` and confirm syntax highlighting works") can't have passed because of this change.
- **Fix:** either fix the claims in the body and changelog, or fix the normal-output path too.

**2. The mintty check reads inherited environment variables, not stdout, so redirected `--help` now gets ANSI escape codes** (`src/bin/bat/app.rs:201-206`, used at `:117`).
- **Why it misfires:** `MSYSTEM` is set by every MSYS2 and Git Bash shell, and child processes inherit it. It says nothing about where stdout goes.
- **Cases that break:**
  - In Git Bash, `bat --help > help.txt` and `bat --help | grep theme` now write escape codes. At base they were plain text: `interactive_output` was false and the auto branch returned false.
  - The same happens on any CI that runs bat under MSYS bash, such as GitHub Actions Windows jobs with `shell: bash`, which set `MSYSTEM`.
- **The comment is wrong about piping:** `app.rs:66` says "piping (bat file | grep foo) still works correctly". That holds only because the file path isn't touched (see finding 1). On the path this PR does change, piping breaks.

**3. `NO_COLOR` is now ignored for `bat --help` in MSYS2 shells.**
- **Where:** `src/bin/bat/app.rs:117`, `_ => interactive_output || is_mintty`.
- **Why:** the help path never checks `env_no_color()` (defined at `app.rs:37`). At base this didn't matter in mintty, because `interactive_output` was false there and help came out uncolored.
- **Case:** `NO_COLOR=1 bat --help` in Git Bash now prints colors.
- **Why it's on this PR:** the gap is older, but this diff is what makes users hit it.
- **Fix:** match the normal-output path at `:458`, e.g. `!env_no_color() && (interactive_output || ...)`.

**4. The root cause is asserted, not shown.**
- **The claim:** the body says `is_terminal()` returns false under mintty "because mintty uses POSIX PTYs that Windows's `isatty()` does not recognize".
- **Why I doubt it:**
  - `std::io::IsTerminal` doesn't call `isatty()` on Windows. Rust std's Windows implementation already looks for msys/cygwin pty named pipes (`msys_tty_on` in std's Windows `io.rs`). I'm going from memory of std's source here; I couldn't check it in this offline review.
  - The MSRV is 1.88 (`Cargo.toml:14`), so every supported toolchain has that check.
  - #3034 may well have a different cause.
- **What the testing shows:** none of the manual steps say they were run, and nothing reproduces the bug before the change. "232 passed" was almost certainly a non-Windows run, where `#[cfg(windows)] fn is_mintty_terminal` isn't compiled.
- **What's needed:** before/after output from an actual mintty session, and the Rust version and how bat was launched.

## Nits

1. **Use the house idiom.** `src/bin/bat/app.rs:202-204`, `.map(|v| v == "mintty").unwrap_or(false)`, is the long form of `.is_some_and(|v| v == "mintty")`. The same file already uses `is_some_and` at `app.rs:38`.
2. **Inline the call at its only use.** `is_mintty` is computed at `app.rs:67`, before argument parsing, but only read at `:117` inside the help branch. Call `Self::is_mintty_terminal()` directly at `:117` and drop the 5-line comment at `:62-66`. The doc comment on the function already says the same thing, and the comment's piping claim is wrong for this path anyway.

Lean: -8 lines possible
