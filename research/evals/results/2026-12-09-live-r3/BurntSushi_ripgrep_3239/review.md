Important: 5, Nit: 3, Pre-existing: 0

This adds a new flag, and the one case it should cover most (unreadable directories) isn't handled. It also commits two scratch files and adds tests that share mutable global state and can fail at random. I'd request changes, and on a busy day I'd probably close it and ask for a feature-request issue first. That last part is my own call, not a written rule: ripgrep has no CONTRIBUTING file and no written AI policy.

## Important

**1. Two scratch files are committed: `pullrequest.txt` and `purpose.txt` at the repo root (diff.patch:325–562).**
- `purpose.txt` is an instruction prompt: "I want to: Add a new CLI flag… Files to modify: crates/cli/src/args.rs… Add tests".
- `pullrequest.txt` is a 210-line generated description that doesn't match the real body.
- Neither belongs in the tree, and together they mark the PR as unreviewed machine output. Delete both.

**2. The flag misses permission errors from directory traversal, which is the case its motivation describes.**
- `handle_search_error` only runs when `searcher.search()` fails (`crates/core/main.rs`, at the two edited call sites). That covers a file that can't be opened.
- An unreadable directory fails earlier, inside the `ignore` walker. That error goes to `HaystackBuilder::build_from_result` at `crates/core/haystack.rs:38`, which calls `err_message!("{err}")` directly.
- Concrete case: `mkdir d; chmod 000 d; rg --suppress-error=nopermission foo .` still prints `rg: ./d: Permission denied` and exits 2.
- The body's motivation ("locked-down system directories", "large monorepos") is exactly this case. The doc text ("permission denied errors are not printed") and the summary ("during file traversal and searching") both promise more than the code does.
- Every place a permission error reaches `err_message!`:
  - `crates/core/main.rs` sequential `search` (covered)
  - `crates/core/main.rs` `search_parallel` (covered)
  - `crates/core/haystack.rs:38`, reached from every search mode and from `--files` (not covered)
- Note that walker errors arrive as `ignore::Error`, not `io::Error`, so the current helper's signature can't handle them as written.

**3. The new unit tests race on a process-wide static and can fail at random.**
- The four tests in `crates/core/main.rs` `mod tests` each call `reset_errored()` and then assert on `ERRORED`, a global `AtomicBool` in `crates/core/messages.rs:25`.
- `cargo test` runs tests in parallel threads by default.
- Example: `handle_search_error_permission_skip_does_not_set_errored` asserts `!errored()`. If `handle_search_error_non_permission_always_sets_errored` (or the default-mode test) sets the flag in between, the assertion fails. The leading `assert!(!errored())` lines race the same way.
- Fix options:
  - Have the helper return whether the error counts, and test that return value. This also removes `reset_errored` and the test-only addition to `messages.rs`.
  - Or drop the unit tests and add an integration test under `tests/` that uses a `chmod 000` file.

**4. The tests wouldn't catch a regression in the behavior users see.**
- No test checks that a message is or isn't printed. Silencing is half of the feature, and `err_message!` only prints when `messages()` is true, which is false in unit tests.
- No test runs the binary to check the exit code.
- If someone wired `args.suppress_error()` into only one of `search`/`search_parallel`, or never passed it from `HiArgs`, every new test would still pass.
- ripgrep's own pattern for behavior like this is an `rgtest!` integration test in `tests/` that checks stderr and exit status.

**5. The body's claims go beyond what's shown, and it leaves out the gaps.**
- "Existing tests pass" comes with no command output, and per finding 3 the new tests are flaky.
- "suppresses output AND treats these files as skipped (exit code unaffected)" is false for directories (finding 2), and the body doesn't mention that limit.
- The body has an orphaned bullet group with no heading (lines 15–16: "Added `handle_search_error()` helper…"). That's a leftover from editing generated text.

## Nit

**1. The values `permission` and `nopermission` read as opposites, but both suppress the message.**
- In ripgrep, `no` means negation (`--messages` / `--no-messages`), so `nopermission` looks like "turn off permission suppression".
- Separately, `--suppress-error=permission` is just `--no-messages` limited to one error kind. The body doesn't say why the existing flag isn't enough.

**2. The zsh completion doesn't list the choices.**
- `crates/core/flags/complete/rg.zsh:202` ends in a bare `:kind`.
- The other choice flags list theirs, e.g. `--color=…:when:((never\:… auto\:… always\:…))` at `rg.zsh:310` and `--sort` at `:253`.
- It also sits in the `(messages)` exclusion group, so zsh won't offer it after `--no-messages`. That's probably unintended.

**3. The doc text is awkward:** "The only supported value for now is 'permission' related behavior" (`crates/core/flags/defs.rs`, in `doc_long`). It also lists two supported values right after.

## Lean

- `handle_search_error` (`crates/core/main.rs:18–43`) uses a `let mut handled` flag around a nested `if let` / `match`. A single `match (err.kind(), suppress)` with three arms does the same job: skip returns, silence calls `set_errored()` and returns, and the fallback calls `err_message!`. About 8 fewer lines, and it reads faster.
- `reset_errored` in `crates/core/messages.rs:141–144` goes away if the tests are rewritten as in Important 3.

Lean: -235 lines possible (mostly the two committed scratch files, ~225 lines; ~10 from the helper and test scaffolding)
