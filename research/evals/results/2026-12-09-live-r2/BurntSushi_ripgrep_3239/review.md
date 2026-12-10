I'd close this PR. It commits two AI-scratchpad files, the `nopermission` mode doesn't handle unreadable directories, which is the common case, and the new tests share global state and race each other.

Important: 5, Nit: 3, Pre-existing: 0

### Important

**1. Two leftover AI-tooling files are committed: `pullrequest.txt` and `purpose.txt`.**
- `diff.patch:325-562` adds both at the repo root.
- `purpose.txt` is the prompt given to a code generator ("I want to: … Files to modify: crates/cli/src/args.rs, … crates/searcher/src/searcher/glue.rs … Add tests"). It names files this PR doesn't touch.
- `pullrequest.txt` is a 210-line generated description.
- Either file alone gets this closed on sight. The fix is to delete both. The maintainer has commented on AI use (`policy.md`, #3052), so this matters more here than usual.

**2. The flag misses permission errors from directory traversal, which the body says it covers.**
- The body claims it handles "permission-denied errors during file traversal and searching". `handle_search_error` is only called where `searcher.search()` fails (`crates/core/main.rs:157`, `:223`).
- Walk errors go through `HaystackBuilder::build_from_result`, which still runs `err_message!("{err}")` unconditionally (`crates/core/haystack.rs:38`). That macro prints and sets the errored flag.
- Failing case: `mkdir -p d/locked && chmod 000 d/locked && rg --suppress-error=nopermission foo d`. It still prints `d/locked: Permission denied` and exits 2.
- An unreadable directory is the main real-world reason anyone wants this flag ("locked-down system directories" in `pullrequest.txt`), so the `nopermission` promise of "exit code unaffected" is false in that case.
- `--files` mode (`files` / `files_parallel`) has the same gap.
- Every place a permission error can surface needs the same treatment: `haystack.rs:38`, `main.rs:157`, `main.rs:223`.

**3. The new unit tests race on one global flag, and they can't tell "silenced" apart from "printed".**
- Race: all four tests in `crates/core/main.rs` `mod tests` call `reset_errored()` and then assert on the process-wide `ERRORED` static (`messages.rs:25`). `cargo test` runs tests on parallel threads.
- Example: if `handle_search_error_default_sets_errored_for_permission` sets `ERRORED` between the reset and the assert in `handle_search_error_permission_skip_does_not_set_errored`, the skip test fails. If another test resets the flag mid-run, the `*_sets_errored` tests can fail the same way.
- Weak assertion: `handle_search_error_permission_silence_sets_errored` would still pass if `PermissionSilence` fell through to `err_message!`, because `err_message!` also sets errored (`messages.rs:84`). No test checks that the message is suppressed, the flag's whole point.
- The exit-status contract is also untested. `crates/core/main.rs:120-126` maps errored to exit codes, and nothing exercises it with the flag.
- Fix: drop the `reset_errored` test hook and add one integration test in `tests/` (the repo's `rgtest!` harness) that runs `rg` on an unreadable file and checks stderr and the exit code.

**4. The body claims things it doesn't show.**
- "Existing tests pass" and "Unit tests for the error handler covering mode × error type" come with no command output, and the tests are flaky (finding 3).
- `pullrequest.txt:499` says the parsing test "Catches invalid values via an error", but `test_suppress_error` (`defs.rs`) never passes an invalid value.
- `pr-body.md:15` is an orphan bullet: the `**Search** (main.rs)` heading above it is missing.
- The body is a generated file-by-file changelog with no example run of `rg` showing the new behavior.

**5. `--suppress-error=permission` mostly duplicates `--no-messages`, and the value names are confusing.**
- `--no-messages` already hides these messages and keeps exit 2. `PermissionSilence` is that behavior limited to one error kind.
- `permission` and `nopermission` both mean "suppress", and the `no` prefix flips the exit-code behavior. Elsewhere in ripgrep, `--no-X` means "turn X off" (`--no-messages`, `--no-ignore-messages`).
- The doc text shows the confusion: "The only supported value for now is 'permission' related behavior" (`defs.rs` `doc_long`).
- There's also no linked issue or maintainer discussion for adding a new top-level flag, and the FAQ's stance on not breaking existing users suggests extra flags need a motivating issue. This is the likeliest reason for a "not interested" close even after 1–4 are fixed.
- If it continues, one mode is enough: the one that changes the exit code.

### Nit

- **Flag placement:** `defs.rs:155` puts `/// --suppress-error` before `-A/--after-context`. Flag definitions in this file are alphabetical, so it belongs next to `StopOnNonmatch`, like its `FLAGS` entry.
- **Zsh completion:**
  - `rg.zsh:202` puts `--suppress-error` inside the `'(messages)'` exclusion group, so zsh won't offer it after `--no-messages`, even though the two combine fine.
  - `:kind` gives no value list. `--color`, `--engine` and `--sort` (`rg.zsh:83`, `:253`, `:310`) list their choices.
- **Lean:** `handle_search_error` (`main.rs:19-43`) uses a `let mut handled` flag plus a nested `if let` / `match`. A single `match (err.kind(), suppress)` that returns early for the two suppressed arms, then falls through to `err_message!`, does the same and reads faster.

Lean: -330 lines possible. That's 225 for the two scratch files, about 60 for the flaky unit tests and the `reset_errored` hook (replaced by one integration test), and about 45 if the `PermissionSilence` mode and its plumbing go.
