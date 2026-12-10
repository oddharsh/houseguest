Important: 4, Nit: 3, Pre-existing: 0

I wouldn't merge this as it stands. The biggest problem is that the flag doesn't reach the place where most permission-denied messages come from.

## Important

### 1. Feature gap: unreadable directories are not covered

**`crates/core/haystack.rs:38` (reached from `crates/core/main.rs:214` and from the walk in `search`)**

- **What the PR changes:** `handle_search_error` is called only when `searcher.search(&haystack)` returns `Err` (`crates/core/main.rs:157` and `:223`). That only happens when an entry the walker already yielded can't be opened or read.
- **What it misses:** a directory the walker can't open never becomes a haystack. It comes back as `Err(ignore::Error)` and goes to `HaystackBuilder::build_from_result`. That function calls `err_message!("{err}")` unconditionally, which prints the message and calls `set_errored()`.
- **Concrete case:** `mkdir d && chmod 000 d && rg --suppress-error=nopermission foo .` still prints `rg: ./d: Permission denied (os error 13)` and exits 2.
- **Why it matters:** this is the "large monorepos, locked-down system directories" case the motivation cites. The doc text says the flag covers "permission denied errors", and the body says it controls errors "during file traversal and searching". Neither is true for traversal.
- **Same gap in `--files`:** `files` and `files_parallel` in `main.rs` also go through `build_from_result`, so the flag does nothing there either.
- **Fix needed:** `build_from_result` needs the mode, and it has to look through `ignore::Error` (`WithPath` / `WithDepth` / `Io`) to find the underlying `io::ErrorKind`.

### 2. Stray scaffolding files committed to the repo root

**`pullrequest.txt` (new, 210 lines) and `purpose.txt` (new, 15 lines)**

- `purpose.txt` is a prompt to a code generator ("I want to: Add a new CLI flag… Files to modify: crates/cli/src/args.rs … Add tests").
- `pullrequest.txt` is a second, longer PR description.
- Neither file belongs in the tree, and the body doesn't mention either.
- Inside `pullrequest.txt`, the test section claims `test_suppress_error` "Catches invalid values via an error". The test at `crates/core/flags/defs.rs:205` never passes an invalid value.
- The repo has no written AI policy. Even so, committing the generator's prompt is something this maintainer would close the PR over on its own.

### 3. Flaky tests: unit tests race on the process-global `ERRORED` flag

**`crates/core/main.rs` test module (`handle_search_error_*`, roughly `:253–306` in the diff) and `crates/core/messages.rs:142` (`reset_errored`)**

- `ERRORED` is a single `static AtomicBool`, and `cargo test` runs tests in this binary on parallel threads.
- **Concrete interleaving:**
  1. `handle_search_error_permission_skip_does_not_set_errored` calls `reset_errored()`.
  2. `handle_search_error_default_sets_errored_for_permission` runs `handle_search_error(None, …)` on another thread, which sets `ERRORED = true`.
  3. The skip test then fails at `assert!(!crate::messages::errored())`.
- The reverse order also breaks it: one test's `reset_errored()` can land between another test's call and its `assert!(errored())`.
- These tests will fail intermittently in CI.
- **Fix needed:** test the exit-status behaviour with integration tests under `tests/`, using the `rgtest!` harness with a real `chmod 000` file or directory and checking the exit code. Unit tests over global state don't work here.
- That would also cover the end-to-end behaviour the body claims, which nothing currently tests.

### 4. Confusing value names

**`crates/core/flags/defs.rs:~190–196` (`doc_choices` / `update`)**

- ripgrep's own convention is that a `no` prefix means "turn this off": `--messages` / `--no-messages`, `--ignore` / `--no-ignore`.
- Here `nopermission` means "suppress more" (no message *and* no exit-2), while `permission` means "suppress the message only".
- **Concrete case:** a user reading `--suppress-error=nopermission` will naturally take it as "don't suppress permission errors", which is the opposite of what it does.
- **Overlap with an existing flag:** `--suppress-error=permission` is just `-s/--no-messages` limited to one error kind. The new flag's docs don't mention `--no-messages` or how the two interact.
- **Process:** there's no linked issue. `.github/ISSUE_TEMPLATE/feature_request.md` asks for the behaviour and its motivation to be described first. A new top-level flag with this naming would get a request to settle the design in an issue before any code.

## Nits

- **Ordering:** `crates/core/flags/defs.rs:155`. The `SuppressError` definition and its test go at the top of the file, before `AfterContext`. Every other flag definition in `defs.rs` is in alphabetical order; this one belongs between `StopOnNonmatch` (`:6634`) and `Text` (`:6693`).
- **Incomplete zsh completion:** `crates/core/flags/complete/rg.zsh:202`. `':kind'` gives no choices. Other choice flags list them, e.g. `:kind:(permission nopermission)`. The entry also isn't in its own exclusion group.
- **Body formatting:** `pr-body.md`. The `main.rs` bullets have lost their bold heading (the blank line before "Added `handle_search_error()`"), and "the Default behavior" has a stray capital.

## Lean

`crates/core/main.rs:19–42`: `handle_search_error` doesn't need the mutable `handled` flag or the nested `if let`/`match`. This shorter version does the same thing:

```rust
if err.kind() == PermissionDenied {
    match suppress {
        Some(SuppressErrorMode::PermissionSkip) => return,
        Some(SuppressErrorMode::PermissionSilence) => { set_errored(); return }
        None => {}
    }
}
err_message!(...);
```

In `defs.rs`, the `binding` temporary can also be folded into `convert::str(&v.unwrap_value())?`.

Lean: -9 lines possible
