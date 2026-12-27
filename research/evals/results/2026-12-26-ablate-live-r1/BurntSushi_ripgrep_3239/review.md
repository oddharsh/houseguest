Important: 4, Nit: 3, Pre-existing: 0

## Important

### Committed scratch files

**1. `pullrequest.txt` and `purpose.txt` are committed at the repo root.**
The diff adds both files: `+++ b/pullrequest.txt` (210 lines) and `+++ b/purpose.txt` (15 lines). `purpose.txt` is a prompt for the change ("I want to: Add a new CLI flag called --suppress-error … Files to modify: crates/cli/src/args.rs … Add tests"). `pullrequest.txt` is a second, longer copy of the PR description. Neither file belongs in the tree. Together they show a generated change submitted without review, and that is what BurntSushi pushes back on in practice (see policy.md). It also contradicts itself: `purpose.txt` asks for edits to `crates/searcher/src/searcher/glue.rs` and `crates/cli/src/args.rs`, but the diff touches neither.
Basis: read

### The flag misses the case it claims to cover

**2. Permission errors from directory traversal still print and still force exit status 2.**
The body says the flag controls "permission-denied errors during file traversal and searching". But `handle_search_error` is wired in only at the two `searcher.search(&haystack)` error arms (`crates/core/main.rs:~157` and `~223`). Walk errors go through `haystack_builder.build_from_result` (`crates/core/main.rs:139`, `214`). That reaches `crates/core/haystack.rs:37-39`:
```
Err(err) => {
    err_message!("{err}");
```
That path never checks the flag.

Case: `mkdir d && chmod 000 d && rg --suppress-error=nopermission foo .`. The unreadable directory is reported by the `ignore` walker, not by the searcher. It still prints `rg: ./d: Permission denied (os error 13)` and exits 2. This is the most common permission-denied case (`rg foo /`, home directories, etc.), so the flag doesn't do what the body and doc say.

The `--files` paths (`main.rs:337`, `398`) have the same gap. Separately, walk errors are `ignore::Error`, not `io::Error`, so the helper's `err.kind()` check couldn't be reused there without unwrapping (`ignore::Error::io_error()`).
Basis: read

### Flaky tests from shared global state

**3. The new unit tests race on the process-global `ERRORED` static.**
`crates/core/messages.rs:25` makes `ERRORED` a single process-wide `AtomicBool`. Each test in `crates/core/main.rs`'s new `mod tests` resets it, calls `handle_search_error`, then asserts on it. libtest runs `#[test]`s on parallel threads by default.

Case: `handle_search_error_permission_skip_does_not_set_errored` runs `reset_errored()`. Then `handle_search_error_non_permission_always_sets_errored` runs `err_message!` → `set_errored()` on another thread. The first test's `assert!(!crate::messages::errored())` then fails. The reverse interleaving can also make the first `assert!(!errored())` after a reset fail.

`cargo test` will fail intermittently in CI. These tests need to serialise or avoid the global (for example, test the decision as a pure function that returns `(print, set_errored)`). The added `#[cfg(test)] reset_errored()` exists only to support this pattern.
Basis: argued (the race comes from libtest's default parallelism; I didn't run it)

### Ignores a contract stated in a touched file

**4. `handle_search_error` calls `set_errored()` directly, which the touched module says callers must not do.**
`crates/core/messages.rs:135-136`: "Callers should not use this directly. Instead, it is called automatically via the `err_message` macro."

The new `crates/core/main.rs` helper (the `PermissionSilence` arm) calls `crate::messages::set_errored()` directly. This adds a second, silent way to set the exit-status flag without a message, which the module design (`messages.rs:9-15`) says goes together with emitting the message. The PR edits `messages.rs` but doesn't update this comment or justify the bypass.

The design question behind it: `--suppress-error=permission` (silence, but keep exit 2) mostly overlaps with the existing `--no-messages` (`defs.rs:4815-4822`: "suppresses … messages related to the failed opening and reading of files", and exit status is unchanged). The body doesn't explain why a second, narrower knob is needed.
Basis: read

## Nits

- **Value names are confusing.** `--suppress-error=permission` and `--suppress-error=nopermission` (`defs.rs` `update`) both suppress the message. The `no` prefix reads as "don't suppress permission errors", but it actually means "also ignore them for exit status". ripgrep uses `no-` to mean negation (`--no-messages` / `--messages`, `defs.rs:4806-4809`). Basis: read
- **Struct is out of order.** `struct SuppressError` sits at the top of `defs.rs` (line 155, before `AfterContext`). Every other flag struct in the file is in alphabetical order, so it should go after `StopOnNonmatch`. Basis: read
- **zsh completion is in the wrong group and lacks choices.** The new line is inside the `'(messages)'` exclusion group in `rg.zsh`, so zsh treats `--suppress-error` as mutually exclusive with `--no-messages`/`--messages`. That isn't true for the parser. The line also doesn't list the choices (`:kind:(permission nopermission)`). Basis: read

On the current diff I would not merge. Finding 2 alone means the flag doesn't solve the problem the body describes.
