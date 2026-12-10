Important: 4, Nit: 2, Pre-existing: 0

## Important

### 1. The flag doesn't cover errors from walking directories, which is the case it's for
- **`crates/core/main.rs:16-42` (`handle_search_error`) is only called from `search` (line 157) and `search_parallel` (line 223).** That only covers errors from `searcher.search()`, which means a *file* that exists but can't be opened.
- **Unreadable directories take a different path.** The walker reports them through `HaystackBuilder::build_from_result` at `crates/core/haystack.rs:37-40`, which calls `err_message!("{err}")` with no check for the new flag.
- **Concrete case:** run `rg --suppress-error=nopermission foo /` as a non-root user, or any tree with a `chmod 000` subdirectory. It still prints `rg: /root: Permission denied (os error 13)` and exits 2.
- **The body claims more than the code does.** It says the flag controls permission-denied errors "during file traversal and searching". So does the committed `pullrequest.txt` ("encountered while traversing and searching files").
- **`--files` mode is also missed.** `files` and `files_parallel` only go through `build_from_result`, so the flag has no effect there.
- **The fix needs to reach `build_from_result`, not just the search arms.** One catch: `ignore::Error` wraps the `io::Error`, so its kind has to be read with `Error::io_error()`.

### 2. The new tests race on a shared global and will flake
- **Where:** the four tests at `crates/core/main.rs:270-321` all write the process-wide `ERRORED` static (`crates/core/messages.rs:25`). They use `reset_errored()` and `set_errored()`, or reach `set_errored()` through `err_message!`.
- **Why it's a race:** `cargo test` runs tests in the same binary on parallel threads.
- **Concrete case:**
  1. `handle_search_error_permission_skip_does_not_set_errored` calls `reset_errored()`.
  2. `handle_search_error_non_permission_always_sets_errored` runs on another thread and sets `ERRORED = true`.
  3. The first test's `assert!(!crate::messages::errored())` fails.
- **Same problem the other way:** any test's opening `assert!(!errored())` can fail after another test's `set_errored()`.
- **What the repo does elsewhere:** flag behavior is usually tested end-to-end in `tests/feature.rs` (the `rgtest!` harness, separate processes), which avoids shared state.

### 3. Stray working files are committed
- **What:** the diff adds `pullrequest.txt` (210 lines) and `purpose.txt` (15 lines) at the repo root.
- **Why they can't merge:** they are a generated PR description and a prompt or task note ("I want to: … Files to modify: crates/cli/src/args.rs … Add tests"). Neither belongs in the tree.
- **They also contradict the change.** `purpose.txt` lists `crates/cli/src/args.rs` and `crates/searcher/src/searcher/glue.rs`, and the PR touches neither. `pullrequest.txt` says the parse test "Catches invalid values via an error", but `test_suppress_error` (`crates/core/flags/defs.rs:86-97`) tests no invalid value.

### 4. The flag's naming and design go against ripgrep's conventions, and the code ignores a comment in a file it touches
- **The `no` prefix means the opposite here.** In ripgrep, `no` marks a flag's negation (`--messages` / `--no-messages`, `--ignore` / `--no-ignore`).
  - In this PR, `--suppress-error=nopermission` (`defs.rs:76-78`) suppresses *more* than `=permission`: it hides the message *and* drops the exit-2.
  - `--suppress-error=permission` reads as "suppress permission errors", and it is close to what `--no-messages` already does for every error.
  - A user can't tell from the value names which one changes the exit status.
- **The design needs maintainer sign-off first.** ripgrep's owner is conservative about adding flags (see #3052 in `policy.md`: "_not_ breaking existing users of ripgrep is way more important…"). The body links no issue where this was discussed.
- **`set_errored` is called directly despite its doc comment.** `crates/core/messages.rs:133-136` says: "Callers should not use this directly. Instead, it is called automatically via the `err_message` macro." The new `PermissionSilence` arm (`main.rs:31-33`) calls `crate::messages::set_errored()` directly. That splits "errored" from "message printed", which the module doc (`messages.rs:12-15`) describes as one mechanism.

## Nits
- **Zsh completion is missing the choices.** `crates/core/flags/complete/rg.zsh:202` adds `'--suppress-error=[…]:kind'` with no choices. Peer flags with choices list them (`--engine` at line 83, `--sort` at 253, `--color` at 310). The entry is also inside the `'(messages)'` exclusion group, so completion treats it as mutually exclusive with `--no-messages`/`--messages`, which the code doesn't enforce.
- **No end-to-end test.** Nothing in `tests/` runs `rg` against an unreadable file or directory to check the printed output and the exit code. That test would have caught finding 1.

## Lean
- **`handle_search_error` (`main.rs:16-42`)** uses a mutable `handled` flag and a nested `if let`/`match`. A single `match (err.kind(), suppress)` with three arms does the same: Skip returns, Silence sets errored, everything else calls `err_message!`.
- **`use crate::flags::SuppressErrorMode`** in the test module (`main.rs:262`) can be dropped, since `use super::*` plus the qualified path in the helper are enough.

Lean: -10 lines possible

I would not merge this as is.
