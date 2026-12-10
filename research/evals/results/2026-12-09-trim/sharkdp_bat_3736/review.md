Important: 3, Nit: 2, Pre-existing: 0

## Important

### `--color=auto` now checks environment variables that don't describe stdout

**`src/bin/bat/app.rs:117`** (with `is_mintty_terminal`, `:200-205`). The new fallback is `interactive_output || is_mintty`, and `is_mintty` is true whenever `MSYSTEM` is set or `TERM_PROGRAM=mintty`. Every MSYS2 or Git Bash shell exports `MSYSTEM`, and so does every process started from one. The variable says nothing about where stdout goes. So in Git Bash:

- `bat --help > help.txt` writes ANSI escape codes into the file.
- `bat --help | grep color` gets escape codes, and the matches break.
- Base sends plain text in both cases, because `is_terminal()` is false for a file or a pipe.

The new comment at `:64-66` says piping "still works correctly." That's true only for file display, and only because the PR never touches `:458`. On the help path, the one this PR changes, piping gets worse. A fix that only applies to a real terminal has to inspect the stdout handle, not the environment.

### The root cause is asserted, never reproduced

The body says `is_terminal()` returns false under mintty "because mintty uses POSIX PTYs that Windows `isatty()` does not recognize." Rust's `std::io::IsTerminal` on Windows doesn't stop at a console check: it also checks whether the handle is a pipe named like an MSYS or Cygwin pty (`msys_tty_on` in std's Windows io module).

If that check works, the premise is wrong, and #3034 has a different cause. Either way, `Closes #3034` rests on an unverified claim.

The "Testing" section has 2 parts, and neither shows a mintty run. "232 passed" covers no Windows path, and the 4 manual steps are instructions with no results. Before this merges, I'd ask for 3 things from a real mintty session:

- the actual value of `std::io::stdout().is_terminal()`;
- `bat --help` on base and on HEAD;
- `bat --help | cat` on HEAD.

### Body and CHANGELOG claim a fix the diff doesn't make

**`CHANGELOG.md:9`** and the body's "regular file display" and "Run `bat somefile.rs` and confirm syntax highlighting works."

The diff changes `use_color` only inside the `matches.get_flag("help")` branch (`app.rs:114-118`). File display still decides color at `app.rs:458`, `Some("auto") => !env_no_color() && self.interactive_output`, and paging, wrapping and `loop_through` (`:463`) all still read the unchanged `interactive_output`.

So if mintty really breaks `is_terminal()`, `bat somefile.rs` is still uncolored after this PR. The changelog line "restoring colored output for `bat --help` and normal file display" would ship a false statement.

The body also says "the output is still treated as interactive," which contradicts the code's own comment that `interactive_output` is left alone on purpose.

## Nits

- **`CHANGELOG.md:9`:** the entry sits at the top of `## Bugfixes`, while the entries around it are appended in PR order. Move it to the end of the section.
- **`app.rs:117`:** `NO_COLOR` is still ignored on this path, unlike `:458`. That's pre-existing for real terminals, but the new branch spreads it to every MSYS2 shell. Fold `!env_no_color()` in if the branch stays.

## Lean

- **`app.rs:197-212`:** the two `#[cfg]` functions can be one expression at the call site: `cfg!(windows) && (std::env::var_os("TERM_PROGRAM").is_some_and(|v| v == "mintty") || std::env::var_os("MSYSTEM").is_some())`. That also replaces `.map(..).unwrap_or(false)` with `is_some_and`.
- **`app.rs:62-66`:** the 5-line comment explains a decision that the first Important finding shows is wrong. It goes with the code.

Lean: -14 lines possible

I wouldn't merge this as it stands.

---

**What the review leaned on.** The main finding is a mismatch about who owns a fact. "Is stdout a terminal?" belongs to the stdout handle. The PR answers it from process-wide environment variables, which every child inherits no matter where its output goes. One way to spot this kind of bug: for each input to a decision, ask whether it can change when only the redirect changes. `MSYSTEM` can't, so it can't be what tells a pipe from a terminal.

The third finding was docs as the check on intent. Comparing the CHANGELOG line against the diff showed the claimed file-display fix was never written.

**To check yourself**

Background: `interactive_output` is computed once at `app.rs:60` from the stdout handle. It feeds 2 separate color decisions: the help path at `:114-118` and the file-display path at `:454-460`. Only one of them was edited.

Where to look: run `bat --help > out.txt` from an MSYS2 shell, then follow the value of `use_color` through `:117` into `display_help` at `:181`.

Say the PR switched to checking the stdout handle's pipe name (what std's `msys_tty_on` does) and applied the result to both decisions. Which of the 3 Important findings would that close, and which would still need a run on real hardware?

Hint: sort the findings into two groups, code that gives a wrong answer and claims nobody tested.
