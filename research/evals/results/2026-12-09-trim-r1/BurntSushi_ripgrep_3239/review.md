Important: 4, Nit: 3, Pre-existing: 0

**Important**

**1. Scratch files committed to the repo root**
- `pullrequest.txt:1-210` is a second copy of the PR description, much longer than the drafted body.
- `purpose.txt:1-15` is the task prompt ("I want to: Add a new CLI flag… Files to modify: crates/cli/src/args.rs … crates/searcher/src/searcher/glue.rs … Add tests"). Neither of the two files in that crate list is touched by the diff.

Neither file belongs in the tree. `purpose.txt` also shows the change was generated from a prompt and not checked against that prompt. On its own, this is enough for the maintainer to close the PR.

**2. The flag misses permission errors from directory traversal, which is the usual way people hit them**
- `crates/core/haystack.rs:37-39`: walker errors still go through `err_message!("{err}")`. That calls `set_errored()` unconditionally and never looks at `suppress_error`.
- Concrete case: `mkdir -p d/locked && chmod 000 d/locked && rg --suppress-error=nopermission foo d`. ripgrep still prints `rg: d/locked: Permission denied (os error 13)` and exits 2. That is the `rg pattern /` or monorepo case the motivation describes.
- `handle_search_error` at `crates/core/main.rs:19-43` only sees errors from `searcher.search()`, meaning a file that was listed but couldn't be opened. `--files` mode (which also goes through `build_from_result`) isn't covered either.
- The body says the flag covers "permission-denied errors during file traversal and searching". For traversal, that's false.
- A fix has to extract the io error from `ignore::Error` (which wraps it, sometimes inside `WithPath`/`WithDepth`) before checking `PermissionDenied`.

**3. Unit tests race on a process-global atomic, so CI will be flaky**
- `crates/core/main.rs:270-325`: all four tests call `reset_errored()`, then assert on the global `ERRORED` (`crates/core/messages.rs:25`).
- `cargo test` runs unit tests on parallel threads. Example failure: `handle_search_error_permission_skip_does_not_set_errored` resets the flag. Then `handle_search_error_default_sets_errored_for_permission` sets it on another thread, and the first test's `assert!(!errored())` fails. The reverse order makes the "sets_errored" tests pass even when the code is wrong.
- Exit-code behaviour like this is tested in `tests/` (integration tests that run the binary), which is also the only way to test a real `PermissionDenied`.
- The body's claim "New tests for --suppress-error behavior are included" (in `pullrequest.txt`) refers to these racy unit tests only.

**4. A new flag with no linked issue, and its CLI design doesn't fit ripgrep's conventions**
- `.github/ISSUE_TEMPLATE/feature_request.md` routes feature requests through an issue; only file-type changes are told to "open a PR". This PR adds a public flag and links no issue.
- The maintainer's comment in #3052 (in policy.md) is that "_not_ breaking existing users of ripgrep is way more important". A new permanent flag is a design commitment he'd want discussed first.
- The values are confusing (`crates/core/flags/defs.rs:183-193`). In ripgrep, `no-` means negation (`--no-messages`/`--messages`). Here, `nopermission` means "silence *and* don't fail", and `permission` means "silence only". Neither name says what it does.
- There's no negated form to reset the flag. Most ripgrep flags have one (`name_negated`), e.g. `NoMessages` at `defs.rs:4808`.
- `--suppress-error=permission` (hide the message, keep exit 2) largely overlaps the existing `--no-messages` (`defs.rs:4819-4821`: "messages related to the failed opening and reading of files"). The body doesn't say why the existing flag isn't enough.

**Nits**
- `crates/core/main.rs:34` calls `crate::messages::set_errored()` directly. The doc comment on that function (`crates/core/messages.rs:135-136`) says "Callers should not use this directly. Instead, it is called automatically via the `err_message` macro." Either follow it or update the comment.
- `crates/core/flags/complete/rg.zsh:202` declares the argument as `:kind` with no values. Other choice flags list theirs (e.g. `:when:(never auto always)`), so completion won't offer `permission`/`nopermission`. The new line also sits inside the `(messages)` exclusion group, so zsh will treat `--suppress-error` and `--no-messages` as mutually exclusive.
- `crates/core/main.rs:25-40`: the `handled` flag and nested `if let`/`match` could be a single `match (err.kind(), suppress)` with early returns.

Lean: -12 lines possible. Most of that is the helper's `handled` bookkeeping, plus replacing the four racy unit tests with one integration test. Separately, the 225 lines of `pullrequest.txt` and `purpose.txt` should go (finding 1).

I would not merge this.
