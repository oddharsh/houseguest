Important: 6, Nit: 4, Pre-existing: 0

I'd close this. If I didn't close it, I'd request changes for the reasons below.

### Important

**1. Two machine-written artifacts are committed to the repo root**
- `pullrequest.txt` (210 lines) is a generated PR writeup and contains a curly apostrophe ("ripgrep’s").
- `purpose.txt` (15 lines) is an agent prompt: "I want to: ... Files to modify: crates/cli/src/args.rs ... crates/searcher/src/searcher/glue.rs ... Add tests". This PR doesn't touch either file it names. The prompt doesn't describe the diff.
- Neither file belongs in the tree. Delete both.

**2. The flag misses permission errors that come from directory traversal, so the body's claim is false**
- The body says the flag suppresses errors "during file traversal and searching". Only the two search sites were changed: `handle_search_error` in `crates/core/main.rs`, called near line 157 (`search()`) and near line 223 (`search_parallel()`).
- Walk errors go a different way. They go through `HaystackBuilder::build_from_result` at `crates/core/haystack.rs:38`, which still runs `err_message!("{err}")`.
- Case: `mkdir -p t/locked && chmod 000 t/locked && rg --suppress-error=permission foo t`. The walker still prints `t/locked: Permission denied` and the exit code is 2.
- That's the most common source of permission-denied noise in ripgrep. The flag doesn't cover it.

**3. The flag mostly duplicates `--no-messages`, and nothing in the PR says why that isn't enough**
- `--no-messages` already covers this case. Its doc at `crates/core/flags/defs.rs:4819` says it suppresses "messages related to the failed opening and reading of files".
- `PermissionSilence` keeps exit code 2 (`main.rs:34`), which matches `--no-messages`. It only narrows the suppression to one error kind.
- The value names are also confusing. Both values suppress the error, yet one reads like a negation.
- The PR links no issue or user request, so there's no argument for a second knob on the same behavior. A new flag in ripgrep needs an issue first that explains why `--no-messages` falls short.

**4. The tests race on a global and don't check what the flag exists to do**
- The 4 tests at `crates/core/main.rs:265-325` each call `reset_errored()` (added at `messages.rs:142`) and then assert on the process-wide `ERRORED` atomic.
- `cargo test` runs tests on parallel threads. So `permission_skip_does_not_set_errored` asserting `!errored()` can fail whenever `non_permission_always_sets_errored` sets the flag between the reset and the assert. The test is flaky by construction.
- None of the 4 tests checks that the message is actually suppressed, which is the user-visible contract.
- `test_suppress_error` in `defs.rs` only parses the 2 valid values. It has no default case (compare `test_color`, which checks `None`) and no invalid-value case.
- Fix: one integration test in `tests/` that runs rg on an unreadable path and asserts both stderr and the exit code. Then the global-state unit tests and `reset_errored` can go.

**5. A touched file's comment says not to call `set_errored`, and the diff calls it anyway**
- `crates/core/messages.rs:133-139` says: "Callers should not use this directly. Instead, it is called automatically via the `err_message` macro."
- `crates/core/main.rs:34` calls `crate::messages::set_errored()` directly.
- Either route the error through the existing macros or explain why this one caller is the exception.

**6. The description makes claims nothing backs up**
- "Existing tests pass" comes with no output.
- `pullrequest.txt` says the parser "Catches invalid values via an error". No test exercises that (see 4).
- "during file traversal" is false (see 2).
- The body also contains a `## Changes` bullet list that narrates the diff, plus a dangling bullet block with no header. Both read as generated text.

### Nits

- **Ordering:** `SuppressError` sits at `defs.rs:155-213`, ahead of `AfterContext`, but every other flag in that file is alphabetical. The new `HiArgs` field after `with_filename` is out of order too.
- **Parsing temporary:** `update` uses `let binding = v.unwrap_value(); let value = convert::str(&binding)?;`. The Color flag (about `defs.rs:827`) does this inline as `convert::str(&v.unwrap_value())?`.
- **zsh completion:** the hand-added `rg.zsh` entry sits inside the `(messages)` exclusion group, so completion treats it as mutually exclusive with `--messages`/`--no-messages`. It also lists no value choices.
- **Control flow:** in `handle_search_error`, the `handled` bool could be an early-returning `match` on `(suppress, err.kind())`. The doc_long phrase "The only supported value for now is 'permission' related behavior" doesn't parse as a sentence.

Lean: -225 lines possible (delete `pullrequest.txt` and `purpose.txt`). If the `--no-messages` argument holds, dropping the flag removes the rest.
