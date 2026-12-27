Important: 4, Nit: 4, Pre-existing: 0

## Important

### Stray files committed

**1. The PR adds two files that aren't part of the change: `pullrequest.txt` and `purpose.txt`, both at the repo root.**
- `pullrequest.txt` is a 210-line second copy of the PR description.
- `purpose.txt` is the prompt the change was generated from: "I want to: Add a new CLI flag called --suppress-error … Files to modify: crates/cli/src/args.rs … crates/searcher/src/searcher/glue.rs … Add tests". It names files the diff never touches.

No maintainer merges either file into the ripgrep root. `purpose.txt` also shows that the change came from an AI prompt, and the body doesn't say so. The owner has commented on AI use before (policy.md cites #3052), so leaving that undisclosed matters.

Basis: read (diff.patch: `new file mode` for `pullrequest.txt` and for `purpose.txt` at lines 541–561)

### The flag misses the permission errors users actually hit

**2. `--suppress-error` only covers errors from opening or reading a file (`main.rs:157`, `main.rs:223`). It does not cover errors from the directory walk.**
- An unreadable directory reaches ripgrep as an `ignore::Error`.
- That error goes through `HaystackBuilder::build_from_result` at `crates/core/haystack.rs:37-38`, which still runs `err_message!("{err}")`.
- `err_message!` calls `set_errored()` unconditionally (`crates/core/messages.rs:82-86`).

**Case:** `rg foo .` with `--suppress-error=nopermission`, where `./secret/` has mode 000. ripgrep still prints `./secret: Permission denied (os error 13)` and exits 2.

The body says the flag handles permission errors "during file traversal and searching", and `doc_long` promises "permission denied errors are not printed and do not cause a non-zero exit status". In both modes, both claims are false for unreadable directories, and that's the most common case (for example `rg foo /` or `rg foo ~`).

Basis: read (haystack.rs:31-41 and messages.rs:82-86 unchanged by the diff; main.rs:150-164 and 213-230 are the only call sites of `handle_search_error`)

### Flaky unit tests

**3. The four new tests in `crates/core/main.rs:265+` race on one process-wide static.**
- Each test calls `crate::messages::reset_errored()` and then asserts on `crate::messages::errored()`.
- Both read and write the global `ERRORED` atomic in `messages.rs`.
- `cargo test` runs the tests of one binary in parallel threads by default.

**Case:** `handle_search_error_permission_skip_does_not_set_errored` resets the flag. Then `handle_search_error_default_sets_errored_for_permission` sets it on another thread. The first test's `assert!(!crate::messages::errored())` then fails. The same interleaving can also break the `assert!(!errored())` right after any test's reset. This makes CI fail intermittently.

**Fix:** have the helper return a decision (print / set errored / neither) and test that value, which removes the global state. Doing this also makes the test-only `reset_errored` unnecessary.

Basis: argued (the interleaving is inferred from cargo's default parallel test runner; I didn't run it)

### A new flag with no issue and a confusing interface

**4. `--suppress-error=permission|nopermission` (`crates/core/flags/defs.rs`, `SuppressError::update`) adds new CLI surface without a linked issue or design discussion, and the interface is hard to read.**
- `nopermission` is the *stronger* suppression. The `no` prefix suggests "don't suppress permission errors", which is the reverse of what it does.
- `=permission` mostly duplicates the existing `--no-messages`. Per `defs.rs:4818-4821`, that flag already hides "messages related to the failed opening and reading of files" and keeps exit status 2. The only difference is scope: `=permission` hides permission errors only, while `--no-messages` hides all open/read errors.
- Only one error kind is supported, so a generic `--suppress-error=KIND` name promises more than the flag does.

ripgrep is careful about adding flags, and the body neither links an issue nor explains why `--no-messages` isn't enough.

Basis: argued (the maintainer's bar for new flags is inferred; the overlap with `--no-messages` is read from defs.rs:4818-4821)

## Nits

- **Zsh completion has no choices.** `crates/core/flags/complete/rg.zsh:202` ends with `:kind`. Peer flags list their values, e.g. `--color=` at rg.zsh:310 and `--engine=` at rg.zsh:83. As written, zsh can't complete `permission`/`nopermission`. Basis: read
- **Flag definition is out of place.** `struct SuppressError` is inserted before `AfterContext` at the top of `defs.rs`. The definitions are otherwise in alphabetical order (`StopOnNonmatch` at 6634, `Text` at 6693). Basis: read
- **Awkward doc wording and no CLI-level test.** "The only supported value for now is 'permission' related behavior" reads poorly. There is also no integration test under `tests/` (for example in `feature.rs`) that checks exit status and stderr against an unreadable file. Basis: read
- **Body problems.** The "Changes" section has an orphaned bullet list for `handle_search_error()` with no heading. The body also says "Existing tests pass" but gives no command, and the claim is unverified. Basis: read

## Lean

In `crates/core/main.rs:19-43`, the `handled` flag can go. Early returns do the same job:

```rust
if err.kind() == PermissionDenied {
    match suppress {
        Some(PermissionSkip) => return,
        Some(PermissionSilence) => { set_errored(); return }
        None => {}
    }
}
err_message!(...)
```

In `SuppressError::update`, the `binding` temporary can also be inlined.

Lean: -7 lines possible

I would not merge this. The stray files alone mean another round, and the unreadable-directory case means the flag doesn't do what its docs say.
