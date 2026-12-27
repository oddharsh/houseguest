I've read the diff, the body and the error paths in `main.rs`, `haystack.rs` and `messages.rs`. Here's the review.

Important: 4, Nit: 3, Pre-existing: 0

### Important

**1. The flag misses directory permission errors, which are the common case.** Bug class: a permission error goes around the new handler. The body says the flag controls permission errors "during file traversal and searching." The diff only routes errors from `searcher.search(&haystack)` (`crates/core/main.rs:157`, `:223`). When the walker can't read a directory, the error goes through `HaystackBuilder::build_from_result` at `crates/core/haystack.rs:38`. That path calls `err_message!("{err}")` unconditionally, and the macro calls `set_errored()` (`crates/core/messages.rs:84`).
- Example: run `rg foo /` as a normal user, or search any tree that has a `chmod 000` subdirectory. With `--suppress-error=nopermission` you still get `rg: ./locked: Permission denied (os error 13)` and exit 2.
- Instances:
  - `crates/core/haystack.rs:38`, used by `search` (via `args.walk_builder()` and the haystack iterator), `search_parallel` at `main.rs:214`, and the files/list modes.
  - The files-only paths (`files`, `files_parallel` in `main.rs`) never consult the mode, so `rg --files --suppress-error=nopermission` behaves exactly like the default.
- There's a second problem on top: `ignore::Error` wraps the `io::Error` (`WithPath`, `WithDepth`, `Io`), so matching on kind there would need to unwrap it (`err.io_error()`). A plain `.kind()` check like the one in `handle_search_error` won't port across.

**2. The new unit tests race on a process-global flag.** Bug class: tests that assert on shared static state. `cargo test` runs unit tests on parallel threads. All four tests in `crates/core/main.rs:272-321` call `reset_errored()` and then assert on the same `static ERRORED` (`messages.rs`).
- Example interleaving: `..._permission_skip_does_not_set_errored` resets the flag, then `..._default_sets_errored_for_permission` sets it on another thread. The skip test's `assert!(!errored())` then fails.
- The tests are flaky as written. They also don't exercise the real exit status.
- Fix: delete these four tests and the test-only `reset_errored` (`messages.rs:141-144`). Add one integration test in `tests/` that searches an unreadable file and directory and checks the exit code, which is how `tests/feature.rs` and `tests/regression.rs` test CLI behavior.
- Two caveats for that test: it needs `#[cfg(unix)]`, and it must skip when running as root, because root ignores `chmod 000`.

**3. Two scratch files are committed at the repo root.** `pullrequest.txt` (210 lines) and `purpose.txt` (15 lines) are drafting artifacts: a prompt ("I want to: … Add tests") and a long machine-generated PR write-up.
- `purpose.txt` also names files to modify (`crates/cli/src/args.rs`, `crates/searcher/src/searcher/glue.rs`) that the diff never touches.
- `pullrequest.txt:499` claims the parse test "Catches invalid values via an error". `test_suppress_error` (`defs.rs:86-97`) never passes an invalid value.
- Both files need to go.

**4. The new option largely overlaps `-s/--no-messages`, and its value names read backwards.**
- `--suppress-error=permission` gives the same exit status as `-s`, and only narrows which messages are hidden. The body never says why `-s` (or `2>/dev/null`) isn't enough. The only maintainer comment in `policy.md` (#3052) puts "not breaking existing users" first. A new top-level flag with a "for now" value set (`defs.rs:62`) is a permanent CLI commitment, and nothing in this PR justifies it.
- The value names: `permission` means "silence permission errors" and `nopermission` means "silence them and ignore them for exit status." In ripgrep, `no` means the opposite of the base flag (`--messages`/`--no-messages`, `--ignore`/`--no-ignore`). Here it means "more of the same."
- No issue is linked. ripgrep handles new flags through `.github/ISSUE_TEMPLATE/feature_request.md` first. A flag that shows up with no discussion is the usual reason this kind of PR gets closed.
- Holds if: there's no prior accepted feature request for this flag. I couldn't check that offline.

### Nit

- **`crates/core/main.rs:19-43`: the `handled` flag and nested `if let`/`match` can be one match:**
  ```rust
  match (err.kind(), suppress) {
      (PermissionDenied, Some(PermissionSkip)) => {}
      (PermissionDenied, Some(PermissionSilence)) => messages::set_errored(),
      _ => err_message!(...),
  }
  ```
  That's about 10 fewer lines. The helper also only exists because it's called twice. With finding 1 fixed, it should sit beside the `haystack.rs` path.
- **`crates/core/flags/hiargs.rs:107` and `:323`: `suppress_error` is added after `with_filename`.** `HiArgs` fields and their initializers are otherwise alphabetical, and `LowArgs` (`lowargs.rs:104`) does place it alphabetically.
- **`crates/core/flags/complete/rg.zsh:202`: two problems with the completion entry.**
  - It doesn't offer the value choices. `--engine` (`:83`), `--sort` (`:253`) and `--color` (`:310`) all list theirs.
  - It sits in the mutually exclusive `(messages)` group, so zsh stops offering it once `--no-messages` has been typed.

### Body
- A section heading is missing: the blank line before "Added `handle_search_error()`" should have something like a "**Search** (`main.rs`)" heading.
- "This leaves the Default behavior unchanged" has a stray capital.
- "Existing tests pass" comes with no command or output.

Lean: -235 lines possible (the 225 lines of the two scratch files, plus about 10 in the helper). Deleting the racy unit tests and `reset_errored` removes another 60 lines, but the integration test from finding 2 replaces them.

I wouldn't merge this. I'd close it and ask for a feature request first. If the flag is accepted, the work needed is: cover the walker error path, replace the racy unit tests with an integration test, and delete the scratch files.
