Important: 3, Nit: 1, Pre-existing: 1

**Important**

**1. The fix doesn't touch normal file display, but the body and CHANGELOG say it does**

`is_mintty` is read in one place only: the `--help` branch at `src/bin/bat/app.rs:117` (`_ => interactive_output || is_mintty,`). The colour decision for normal file display is a different line, and the diff leaves it alone. `src/bin/bat/app.rs:458` still reads `Some("auto") => !env_no_color() && self.interactive_output,`. The same unchanged `self.interactive_output` also controls `loop_through` (`:463`), the style components (`:646`, `:652`) and paging (`:334`, `:339`).

So on the body's own premise, step 4 of its manual test ("Run `bat somefile.rs` and confirm syntax highlighting works") would still print plain text. Two texts claim otherwise:
- The PR body says: "This caused `bat --help` (and regular file display) to lose colored output … When either is present … the output is still treated as interactive."
- The CHANGELOG entry (`CHANGELOG.md:25`) says: "restoring colored output for `bat --help` and normal file display."

The code comment at `app.rs:64-66` contradicts both: "we do NOT override interactive_output itself."

Either the fix should cover `:458`, or the body and CHANGELOG should say it only affects `--help`. As written, the description doesn't match the change.

Basis: read

**2. `bat --help` now forces colour whenever `MSYSTEM` is set, even when output is piped or redirected**

`is_mintty_terminal()` (`src/bin/bat/app.rs:201-205`) checks only environment variables:

```rust
std::env::var_os("TERM_PROGRAM").map(|v| v == "mintty").unwrap_or(false)
    || std::env::var_os("MSYSTEM").is_some()
```

`app.rs:117` ORs that result into `use_color`, so stdout is never actually checked. Every MSYS2 and Git Bash shell exports `MSYSTEM`, and child processes inherit it. Three cases that go wrong:
- `bat --help > help.txt` in Git Bash writes ANSI escape codes into the file.
- `bat --help | grep pager` gets coloured input.
- Running bat from a native `cmd`/PowerShell window that was launched from an MSYS2 shell also gets colour.

Before this change, `--color=auto` meant "colour only if stdout is a terminal". The new comment at `app.rs:64-66` says piping "still works correctly". That's true of `interactive_output`, but it's wrong for the colour this branch emits.

Real mintty detection needs to inspect the stdout handle, not the environment. If the PR keeps an env-based check, it should at least not override a redirected stdout.

Basis: read

**3. The premise is probably wrong: Rust's `is_terminal()` already recognises MSYS/Cygwin ptys on Windows**

The body says "`std::io::stdout().is_terminal()` returns `false` because mintty uses POSIX PTYs that Windows's `isatty()` does not recognize." The repo's MSRV is 1.88 (`Cargo.toml:14`). Since `IsTerminal` was stabilised (1.70), std's Windows implementation has fallen back to `msys_tty_on`, which reads the handle's pipe name and looks for `msys-`/`cygwin-` … `-pty`. That logic was carried over from the `atty`/`is-terminal` crates.

If that's right, mintty already reports a terminal, and #3034 has some other cause. The PR would then only add the env-var override, with the false positives from finding 2. The body gives no reproduction showing `is_terminal()` returning `false` under mintty on current Rust. The PR adds no test, and the only testing listed is the existing test suite, which on non-Windows runs the `false` stub.

Basis: argued. The inferred step is the std source: I couldn't open std here to quote `msys_tty_on`.

Holds if: Rust ≥1.70 std's Windows `is_terminal` still includes the msys/cygwin pty-name check.

**Nit**

- `src/bin/bat/app.rs:62-66`: this five-line comment repeats the doc comment at `:197-199`, and part of it is inaccurate (see finding 2). One line pointing to #3034 would be enough.

**Pre-existing**

- `src/bin/bat/app.rs:114-118`: the `--help` colour decision ignores `NO_COLOR`, unlike the main path at `:458` (`!env_no_color() && …`). This PR copies the gap into the new branch: an MSYS2 user with `NO_COLOR` set still gets coloured help.

Not merge-ready: the description overclaims what the change does (finding 1), and the env-var check forces colour into redirected output (finding 2).

Lean: -6 lines possible. Cut the duplicate comment at `:62-66` down to one line (-4). Replace `.map(|v| v == "mintty").unwrap_or(false)` with `.is_some_and(|v| v == "mintty")` (-2).
