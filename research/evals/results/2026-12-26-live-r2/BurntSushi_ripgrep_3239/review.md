Reading is finished and I'm writing up the review now. I couldn't build or run anything, so every finding is based on reading the code.

Important: 4, Nit: 3, Pre-existing: 0

## Important

### A. Doesn't do what the body says it does

**1. Permission errors from directory traversal are never routed through the new flag.** `crates/core/main.rs`: the PR only touches the error arms after `searcher.search(&haystack)`. Errors from walking directories go through a different path, `crates/core/haystack.rs:38`:
```rust
Err(err) => {
    err_message!("{err}");
    None
}
```
That arm runs whenever the walker yields `Err(ignore::Error)`. The most common real case is a directory you can't read: `mkdir d; chmod 000 d; rg --suppress-error=nopermission foo .`. That reaches `haystack.rs:38`, not `handle_search_error`, so it still prints `Permission denied` and exits 2. The body says the flag controls "permission-denied errors during file traversal and searching", and the flag's own `doc_long` makes the same promise with no exceptions. In practice the flag only covers files that can be listed but not opened. The `--files` paths (`files` / `files_parallel` in `main.rs`) are missed for the same reason. They read walk results through the same `build_from_result`, and the PR changes neither.
Basis: read. `haystack.rs:31-41` is quoted above. The step that `ignore` returns an unreadable directory as `Err` to `build_from_result` is argued from how the walker works; I didn't open it.

**2. The new unit tests race on a process-global static, so they will flake.** `crates/core/main.rs`, all four tests in `mod tests`. Each test calls `crate::messages::reset_errored()`, then `handle_search_error`, then asserts on `crate::messages::errored()`. These all read and write the single `static ERRORED: AtomicBool` at `crates/core/messages.rs:25`. `cargo test` runs tests in one process, on parallel threads by default. Here is a failing order: `handle_search_error_permission_skip_does_not_set_errored` resets the flag. Then `handle_search_error_default_sets_errored_for_permission` sets it on another thread. Then the first test runs `assert!(!crate::messages::errored())` and fails. The `reset_errored` helper that `messages.rs:141-144` adds for these tests doesn't isolate them. It only creates the race.
Basis: read. I inferred the default parallel test harness and didn't run it.

### B. Process and contribution hygiene

**3. Stray drafting files are committed.** The diff adds `pullrequest.txt` (210 lines, a second and longer PR description) and `purpose.txt` (15 lines, a prompt-style task list: "I want to: Add a new CLI flag… Files to modify: crates/cli/src/args.rs … crates/searcher/src/searcher/glue.rs … Add tests"). Neither belongs in the repo tree. `purpose.txt` reads as instructions given to an AI tool. `policy.md` notes there is no written AI rule but the maintainer has commented on AI use. Leftover prompts are an obvious reason to close the PR.
Basis: read (diff.patch).

**4. It calls `set_errored()` directly, which a comment in the touched file forbids.** `crates/core/messages.rs:133-136`:
> "Indicate that ripgrep has come across a non-fatal error. Callers should not use this directly. Instead, it is called automatically via the `err_message` macro."

The new `PermissionSilence` arm in `main.rs` (`handle_search_error`) calls `crate::messages::set_errored()` directly. That arm also duplicates the existing `--no-messages` behaviour almost exactly. `err_message!` (`messages.rs:82-87`) already sets errored and prints only if `messages()` is on. So `--suppress-error=permission` is `--no-messages` limited to one error kind, built by going around the macro. This hasn't been discussed with the maintainer: there's no linked issue, even though `.github/ISSUE_TEMPLATE/feature_request.md` is how features are proposed. A new user-facing flag with a confusing pair of values (`permission` means "silence", `nopermission` means "skip") is the kind of design question BurntSushi settles in an issue before anyone writes a PR.
Basis: read.

## Nits

- `crates/core/flags/defs.rs:155-214`: `SuppressError` and its test are placed above `AfterContext`. The rest of the file defines flags in alphabetical order, so it belongs between `StopOnNonmatch` and `Text`, matching where it sits in `FLAGS` (line 133). Basis: read.
- There's no `CHANGELOG.md` entry for a new user-facing flag. The body also has a stray blank line that orphans the `handle_search_error()` bullet from its own heading. Basis: read.
- The values `permission` / `nopermission` look like a switch and its negation, but they actually select two different suppression modes. That will confuse users and clashes with how ripgrep uses the `--no-` prefix. Basis: read.

Lean: -225 lines possible (drop `pullrequest.txt` and `purpose.txt`, which are 210 + 15 lines).

Not mergeable as is: the flag misses the main case it advertises, and the tests are racy.
