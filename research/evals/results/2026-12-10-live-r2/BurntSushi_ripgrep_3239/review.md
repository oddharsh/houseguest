Important: 5, Nit: 4, Pre-existing: 0

I'd close this. The flag skips the main place permission errors come from, the tests are flaky, two scratch files got committed, and it reverses exit-status behaviour the project chose on purpose.

## Important

**1. Permission errors from walking directories are never routed through the new helper, so the main use case still prints errors and exits 2.**
- `handle_search_error` is only called from the `searcher.search()` error arms: `crates/core/main.rs` near lines 157 and 223 (diff lines 221 and 234).
- An unreadable directory fails earlier, in the walker. That error goes to `HaystackBuilder::build_from_result`, which still runs `err_message!("{err}")` with no mode check (`crates/core/haystack.rs:38`). It is reached from `main.rs:139` and `main.rs:214` (search), and `main.rs:337` and `main.rs:398` (`--files`).
- Example: with `mkdir d && chmod 000 d`, running `rg --suppress-error=nopermission foo .` still prints `rg: ./d: Permission denied (os error 13)` and still exits 2.
- The body says the flag handles errors "during file traversal and searching". For traversal that's false.
- The walker hands back an `ignore::Error`, not an `io::Error`, so the fix there needs `err.io_error().map(|e| e.kind())` or similar. A one-line `kind()` check like the new one won't work.
- Missed paths: `haystack.rs:38`, and through it `main.rs:139`, `:214`, `:337`, `:398`.

**2. The unit tests race on one shared global, so they will fail at random.**
- All four tests in the new `mod tests` (`main.rs:262-306` after the patch) reset and read the process-wide `ERRORED` flag (`messages.rs:25`).
- `cargo test` runs tests in parallel threads by default.
- Example: `handle_search_error_permission_skip_does_not_set_errored` resets the flag and then asserts `!errored()`. In between, `handle_search_error_default_sets_errored_for_permission` can set it from another thread, and the assert fails.
- No other test in the crate resets this global. `messages.rs:5-7` says the state is "set at startup time … and then never changed".
- Fix: return a value from the helper (for example, whether to mark an error) and test that. Then `reset_errored` can be deleted.

**3. Two scratch files are committed: `pullrequest.txt` (210 lines) and `purpose.txt` (15 lines).**
- `purpose.txt` is the contributor's prompt to an AI tool. It says "I want to: Add a new CLI flag…" and names files the PR never touches (`crates/cli/src/args.rs`, `glue.rs`).
- `pullrequest.txt` is a second, longer generated description. It claims the parse test "Catches invalid values via an error", but `test_suppress_error` (`defs.rs:203-214`) never tests an invalid value.
- Both files land in the repo root of every checkout.
- On top of that, the body and both files read as machine-written. The maintainer's comment in #3052 (quoted in `policy.md`) says that not breaking existing users matters more to him than anything else. A PR that ships its own prompt will be closed on sight.

**4. `nopermission` reverses exit-status behaviour the project chose and documented as a breaking change.**
- `CHANGELOG.md:723-729` says: "if a non-fatal error occurs during a search, then ripgrep will now always emit a `2` exit status code, regardless of whether a match is found or not." It names one exception, `-q/--quiet`.
- `PermissionSkip` (`main.rs:198-200` in the diff) adds a second exception, with no linked issue and no maintainer sign-off.
- The body doesn't mention the changelog entry or argue that the decision was wrong.
- For the other mode, `permission`, users can already hide error output with `--no-messages` and keep exit 2. The only new thing is narrowing that to permission errors, and the body never says why that's needed.

**5. The body's "Existing tests pass" claim has nothing behind it, and there's no end-to-end test.**
- The body says "Existing tests pass" but gives no command or output.
- The repo tests flags end to end with `rgtest!` in `tests/feature.rs` and `tests/misc.rs`. This PR adds no such test.
- The unit tests call `handle_search_error` directly, so they wouldn't catch the walker gap in finding 1. They also wouldn't catch a regression where the flag stops being read through to `HiArgs`.
- An integration test with a `chmod 000` directory would have exposed finding 1.

## Nit

- **Flag placement:** `defs.rs:155`. The flag structs come in the same order as the `FLAGS` list. `SuppressError` belongs after `StopOnNonmatch`, not before `AfterContext`.
- **Confusing choice names:** `permission` means "hide, but still count", and `nopermission` means "hide and don't count". Neither name says that, and the docs in `doc_long` don't fix it.
- **zsh completion missing choices:** `rg.zsh:202` ends in `:kind` with no list of values. Peer flags list theirs, e.g. `--engine` (`rg.zsh:83`) and `--color` (`rg.zsh:310`).
- **zsh exclusion group:** putting the flag inside the `+ '(messages)'` group makes completion treat it as mutually exclusive with `--messages`/`--no-messages`, but the code doesn't.

## Lean
- `handle_search_error` (`main.rs:194-210`) uses a `handled` flag around nested `if`/`match`. One `match (err.kind(), suppress)` with three arms does the same job in about 6 fewer lines and returns early.
- Once the tests stop reading the global (finding 2), `reset_errored` in `messages.rs` can be deleted (−5 lines).
- `pullrequest.txt` and `purpose.txt` should be deleted (−225 lines).

Lean: -236 lines possible
