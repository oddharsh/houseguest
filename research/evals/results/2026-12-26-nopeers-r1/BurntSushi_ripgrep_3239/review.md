Important: 5, Nit: 2, Pre-existing: 0

The flag misses the main case it was written for, it adds two scratch files to the repo, and its new unit tests are racy. I wouldn't merge it as it stands.

### Important

**1. Stray working files are committed to the repo root.**
- `pullrequest.txt` (210 lines) is a second copy of the PR description.
- `purpose.txt` (15 lines) is the author's prompt notes. It says "Add a new CLI flag called --suppress-error…" and lists files to modify that this PR never touches (`crates/cli/src/args.rs`, `crates/searcher/src/searcher/glue.rs`).

Neither belongs in ripgrep's tree. `purpose.txt` also shows the change was generated from an AI prompt, which the body doesn't say. The maintainer has commented publicly on AI use (see #3052 in `policy.md`), so the generated origin should be stated.
Basis: read (`diff.patch:325`, `diff.patch:541-562`)

**2. Permission errors from directory traversal are not covered, though the body says they are.**
The body says the flag controls "permission-denied errors during file traversal and searching". The diff only changes the two `searcher.search()` error arms in `crates/core/main.rs`, at lines 157 and 223. Errors from walking directories come through `HaystackBuilder::build_from_result`, and that path is untouched:

```
crates/core/haystack.rs:37-38   Err(err) => { err_message!("{err}"); None }
```

Case: `rg foo /` with an unreadable `/root`. The walker's `ignore::Error` for `/root` reaches `haystack.rs:38`. It still prints `Permission denied (os error 13)` and still sets ERRORED, so the exit code is 2 even with `--suppress-error=nopermission`. Only files that fail to *open* are suppressed. The same gap exists in `--files` mode (`files`/`files_parallel`), which never calls `handle_search_error`. Unreadable directories are the usual reason people want this flag, and the flag's doc text doesn't mention the gap.
Basis: read (`main.rs:139`, `main.rs:214` and `haystack.rs:31-41`; I didn't confirm that `ignore::Error` keeps the `PermissionDenied` kind, but the error goes through `err_message!` either way)

**3. The new unit tests race on a process-wide static and will be flaky.**
All four tests in `crates/core/main.rs` (`mod tests`, added after line 262) reset and then assert on `messages::ERRORED`. That is one process-global `AtomicBool` (`messages.rs:25`), and libtest runs tests on parallel threads by default.

Case: `handle_search_error_default_sets_errored_for_permission` calls `set_errored()` (through `err_message!`) between `handle_search_error_permission_skip_does_not_set_errored`'s `reset_errored()` and its `assert!(!errored())`. That assert then fails. In the other direction, a concurrent `reset_errored()` can falsify the `assert!(errored())` checks. ripgrep's behavior tests normally go in `tests/` as integration tests (`tests/feature.rs`, `tests/regression.rs`). There, each run is its own process, and an unreadable file would also exercise the real search path. The PR has no integration test at all.
Basis: argued (that libtest interleaves these particular tests is inferred from its default parallel runner, not observed)

**4. The PR ignores a comment in a file it touches.**
`crates/core/messages.rs:135-136` says of `set_errored`: "Callers should not use this directly. Instead, it is called automatically via the `err_message` macro." The new `handle_search_error` calls `crate::messages::set_errored()` directly at `main.rs:34`. It is the only direct caller outside `messages.rs`. The PR also adds `reset_errored()` (`messages.rs:141-144`), which breaks the module's stated invariant that this state is "set at startup time … and then never changed" (`messages.rs:7`) and exists only for the racy tests above.
Basis: read

**5. The flag's design repeats existing behavior and fights ripgrep's naming convention, with no issue behind it.**
- `--suppress-error=permission` hides the message but still exits 2. For the only errors this PR actually reaches (file open/read in the search arms), that is what `--no-messages` already does: `defs.rs:4819-4821` documents it as suppressing "messages related to the failed opening and reading of files". `err_message!` (`messages.rs:82-86`) still sets ERRORED, so the exit code still reflects the error. The only difference is that this mode keeps non-permission messages.
- In ripgrep, the `no` prefix means negation (`--no-messages`/`--messages`, `defs.rs:4806-4810`). Here, `nopermission` means "suppress more", which reads backwards.
- The body links no issue for a new user-facing flag, and every new flag is permanent surface area. The feature-request template (`docs/.../feature_request.md:12-17`) asks for the behavior and motivation to be set out as a request first. I'd ask for an issue before reviewing the flag itself.

Basis: read

### Nits

- **`crates/core/flags/defs.rs:155`**: `struct SuppressError` and its test sit at the top of the file, before `AfterContext`. Flags in this file are defined in alphabetical order (e.g. `NoMessages` at 4799, `Stats` at 6578), so it belongs near `StopOnNonmatch`. Basis: read
- **No `CHANGELOG.md` entry**: `CHANGELOG.md:3` is the "Unreleased" section, where user-visible flags get listed. Basis: read

Lean: -225 lines possible. Dropping `pullrequest.txt` and `purpose.txt` removes 225 lines. More can go:
- Dropping the `PermissionSilence` mode, since `--no-messages` already covers it, removes about 10 more.
- Replacing the `handled` flag in `handle_search_error` with an early-return `match` saves a few lines.
- `reset_errored` goes away if the tests move to `tests/`.
