Important: 5, Nit: 3, Pre-existing: 0

I'd request changes. The two stray files would get this closed quickly, and the flag also leaves out the case its description promises to handle: permission errors from walking directories.

## Important

**1. Two drafting files are committed: `pullrequest.txt` (210 lines) and `purpose.txt` (15 lines).**
- `purpose.txt` is a prompt someone wrote for a tool: "I want to: Add a new CLI flag… Files to modify: crates/cli/src/args.rs … crates/searcher/src/searcher/glue.rs … Add tests". The diff never touches two of the files it lists.
- `pullrequest.txt` is a second, much longer machine-written PR description. It walks through every function signature, and it claims "Catches invalid values via an error" for `test_suppress_error`, which never tests an invalid value (`defs.rs:204-214`).
- Fix: delete both files from the branch.

**2. The flag does nothing for permission errors raised while walking directories, which is the main case the description names.**
- The PR body says the flag controls permission errors "during file traversal and searching". The diff only reroutes errors from `searcher.search()` (`main.rs:157`, `main.rs:223`).
- An unreadable directory fails in the `ignore` walker instead. That error reaches `haystack.rs:38` (`err_message!("{err}")`), which this diff leaves alone.
- Concrete case: `rg foo /` with a `chmod 000` directory under it. With `--suppress-error=nopermission`, rg still prints `rg: /x: Permission denied (os error 13)` and still exits 2.
- `--files` (`files()` / `files_parallel()`) goes through the same `build_from_result`, so the flag has no effect there either.
- Every place a walk error turns into an error message needs the same handling: `haystack.rs:38` (reached by `search`, `search_parallel`, `files`, `files_parallel`). Matching on `ignore::Error` needs `io_error()` to get at the underlying kind, because `ignore::Error` wraps it (for example in `WithPath` / `WithDepth`).

**3. The new unit tests race on a process-wide static, so they can fail at random.**
- `ERRORED` is a global `AtomicBool` (`messages.rs:25`). `cargo test` runs tests in the same binary on parallel threads.
- `handle_search_error_permission_skip_does_not_set_errored` (`main.rs`, in the tests module) resets the flag and then asserts `!errored()`.
- Meanwhile `handle_search_error_non_permission_always_sets_errored` and the other two tests set it to `true`. Whenever they interleave, the "skip" test fails.
- The same race hits the `assert!(!errored())` precondition at the top of all four tests.
- The tests also never check the half of the contract that is about output. `MESSAGES` is false under test, so a regression that printed the error in `PermissionSilence`/`PermissionSkip` mode would still pass. `None` and `PermissionSilence` behave the same in these tests, so the tests can't tell them apart.
- Fix: add an integration test in `tests/` that checks stderr and the exit code against a real unreadable file and directory, and drop `reset_errored`.

**4. The value names are backwards from ripgrep's `no-` convention.**
- In ripgrep, a `no` prefix turns something off (`--no-messages` / `--messages` via `name_negated`, `defs.rs:4808`).
- Here `--suppress-error=nopermission` suppresses *more* than `--suppress-error=permission`: it hides the message and also clears the exit code. Someone reading `nopermission` would expect "don't suppress permission errors".
- `permission` mode also mostly repeats `--no-messages`. The only difference is that `--no-messages` covers every open/read error and not just EACCES.
- A user-facing flag's name and values are permanent. This needs an issue and a design agreed with the maintainer before code, and there is no linked issue.

**5. The body claims things the code doesn't do.**
- "during file traversal": see finding 2.
- "Existing tests pass": the body shows no command output, and finding 3 means the new tests aren't deterministic.
- The "Changes" section has two orphan bullets with no heading (the `main.rs` part). That reads as an edited machine draft.

## Nit

- **The flag is defined in the wrong place in `defs.rs`.** `SuppressError` sits at `defs.rs:155`, before `AfterContext`. Every other flag definition in that file is in alphabetical order, and this one belongs between `--stop-on-nonmatch` (`defs.rs:6632`) and `-a/--text` (`defs.rs:6691`).
- **The zsh completion lists no choices.** `rg.zsh` adds `:kind` with no values, while other choice flags list theirs (`--engine` at `rg.zsh:83`, `--color` at `rg.zsh:310`). It should be `:kind:(permission nopermission)`.
- **`handle_search_error` (`main.rs:19-43`) is more complicated than it needs to be.** The `handled` flag plus nested `if let`/`match` can become early returns: `match (err.kind(), suppress) { (PermissionDenied, Some(Skip)) => return, (PermissionDenied, Some(Silence)) => { set_errored(); return } _ => {} }`, then the `err_message!`. That's about 6 lines shorter. Separately, the `suppress_error()` accessor on `HiArgs` exists only to forward a `Copy` field. That matches how the rest of `HiArgs` is written, so leave it.

Lean: -231 lines possible (225 from the two stray files, about 6 in `handle_search_error`).
