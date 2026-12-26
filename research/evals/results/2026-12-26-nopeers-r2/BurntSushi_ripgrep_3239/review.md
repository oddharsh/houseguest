Important: 4, Nit: 3, Pre-existing: 0

## Important

### 1. Scratch files are committed with the PR
- `pullrequest.txt` (210 lines) and `purpose.txt` (15 lines) are added at the repo root. One is a longer copy of the PR description. The other is the contributor's prompt ("I want to: Add a new CLI flag… Files to modify: crates/cli/src/args.rs… Add tests"). Neither belongs in ripgrep's tree. `purpose.txt` also shows that an AI wrote this change, and the body never says so. `policy.md` says the repo has no written AI rule, but maintainers have commented on AI use, so the safe reading is the strict one. These two files alone would get the PR closed until they're removed.
- Basis: read (`git diff base...HEAD`, the `pullrequest.txt` and `purpose.txt` hunks)

### 2. The flag misses permission errors from directory traversal, which is the case the body promises
- The body says the flag controls "permission-denied errors during file traversal and searching". The diff only changes the error arm after `searcher.search(&haystack)`, at `crates/core/main.rs:154` and `:220`.
- Errors from the walker never reach `handle_search_error`. They go through `HaystackBuilder::build_from_result`, where `crates/core/haystack.rs:37-38` does `Err(err) => { err_message!("{err}"); None }`. That one function is used by `search` (`main.rs:139`), `search_parallel` (`:214`), `files` (`:337`) and `files_parallel` (`:398`).
- Example: `rg --suppress-error=nopermission foo /` with an unreadable subdirectory such as `/root` still prints `rg: /root: Permission denied (os error 13)` and exits 2. That is the most common place users hit permission noise.
- `rg --files` is not covered at all.
- `build_from_result` sees an `ignore::Error`, not an `io::Error`, so getting there needs `ignore::Error::io_error()` or similar. The current helper's design can't reach this case.
- Basis: read (`haystack.rs:31-41`, `main.rs:139,214,337,398`)

### 3. The new unit tests race on a global flag and will flake under `cargo test`
- The four tests at `crates/core/main.rs:265-326` each call `messages::reset_errored()`, call `handle_search_error`, then assert on the global `ERRORED` (`crates/core/messages.rs:25`).
- Rust's test harness runs tests in parallel threads in one process by default. Example: `handle_search_error_permission_skip_does_not_set_errored` resets the flag. Before its `assert!(!errored())`, `handle_search_error_default_sets_errored_for_permission` runs on another thread and calls `set_errored()`. The skip test then fails.
- That same flag is set by any other test that hits `err_message!`.
- Testing this through the binary in `tests/` (exit code and stderr) avoids shared state, and it matches how ripgrep tests flag behavior.
- Basis: argued. The inferred step is the default parallel test harness and the interleaving; I did not run the tests.

### 4. The flag's design is unclear, and nobody agreed to it first
- **Naming:** `--suppress-error=nopermission` (`crates/core/flags/defs.rs:193`) suppresses *more* than `=permission`. ripgrep's `no` prefix always means negation (`--no-messages`/`--messages`; see the comment at `crates/core/flags/complete/rg.zsh:20-22`). So `nopermission` reads as "don't suppress permission errors", the opposite of what it does.
- **Overlap:** `=permission` is `--no-messages` limited to one error kind. `err_message!` already sets the error flag and then prints only when messages are on (`messages.rs:82-86`).
- **Odd wording:** the man text "The only supported value for now is 'permission' related behavior" points to plans for more kinds without saying what they would be.
- **No issue:** the body links no issue or prior discussion. The maintainer is protective of the CLI surface; the #3052 quote in `policy.md` says "_not_ breaking existing users of ripgrep is way more important". A new public flag, with a value grammar he'd have to support forever, would be held until the design is agreed in an issue.
- Basis: argued. That the maintainer wants an issue first is inferred from `policy.md` and the feature-request template, not from a written rule.

## Nits

1. **Direct `set_errored()` call:** `crates/core/main.rs:34` calls `crate::messages::set_errored()` directly. The doc on that function says otherwise (`crates/core/messages.rs:135-136`): "Callers should not use this directly. Instead, it is called automatically via the `err_message` macro." Basis: read

2. **zsh completion is in the wrong group and lacks choices:**
   - At `crates/core/flags/complete/rg.zsh:202` the option sits inside `+ '(messages)'`, which zsh treats as mutually exclusive. So `--suppress-error` won't be offered once `--no-messages` is on the line, though the two are meant to combine.
   - `:kind` lists no choices; it could be `:kind:(permission nopermission)`.
   - Basis: read

3. **Unnecessary `handled` flag:** in `handle_search_error` (`main.rs:19-43`), the mutable `handled` plus nested `if let`/`match` could be one `match (err.kind(), suppress)` that returns early. Basis: read

## Lean
- `pullrequest.txt` and `purpose.txt`: −225 lines.
- The `main.rs` unit-test module (≈63 lines) would be replaced by a short integration test.
- The `handled` bookkeeping: about −6 lines.

Lean: -225 lines possible

I wouldn't merge this as it stands.
