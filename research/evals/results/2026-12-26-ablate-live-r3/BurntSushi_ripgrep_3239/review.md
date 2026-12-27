Important: 4, Nit: 3, Pre-existing: 0

I'd request changes. The flag doesn't cover the most common permission error, and the PR adds stray files, unit tests that race on shared state, and a new flag nobody asked for.

### Important

**1. Permission errors from walking directories aren't handled, though the body says they are**

`crates/core/main.rs:139` and `main.rs:214` turn every walk result into a haystack through `haystack_builder.build_from_result(result)`. For an error, that function goes straight to `crates/core/haystack.rs:38`: `Err(err) => { err_message!("{err}"); None }`. The new `handle_search_error` only runs on errors from `searcher.search(&haystack)` (`main.rs:157`, `main.rs:223`). That covers unreadable *files* only.

- **Case:** a directory under the search root with mode `000`, then `rg --suppress-error=nopermission foo`. The walker can't read the directory, so it returns an `ignore::Error` wrapping EACCES. That error reaches `haystack.rs:38`, which prints `rg: ./locked: Permission denied (os error 13)` and calls `set_errored()`, so the exit code is 2.
- In practice this is the case users hit most: `rg foo /`, or a monorepo with locked-down directories.
- The body says "during file traversal and searching". The doc text says "permission denied errors are not printed" and "do not cause a non-zero exit status". Both are wrong for this case.
- `files()` / `files_parallel()` (`main.rs:337`, `main.rs:398`) use the same `build_from_result`. So `rg --files --suppress-error=…` never suppresses anything.
- **Fix:** handle this inside `build_from_result`, or wherever the walk error's io kind can be checked, so both paths share one rule.

Basis: read. The step from "directory without read permission" to "an `ignore::Error` reaches `haystack.rs:38`" is the walker's normal error path; I didn't run it.

**2. Two scratch files are committed at the repo root**

The diff adds `pullrequest.txt` (210 lines) and `purpose.txt` (15 lines). They're the contributor's drafting notes and prompt. `purpose.txt` reads "I want to: Add a new CLI flag … Files to modify: crates/cli/src/args.rs …".

- Nothing in the repo uses either file, and no maintainer would merge them.
- They also show the change was generated from a prompt. Given that, the gap in finding 1 and the untested behavior below matter more.

Basis: read (`diff.patch`, both `new file mode` hunks).

**3. The new unit tests race on the process-global `ERRORED` flag**

- `crates/core/messages.rs:25` makes `ERRORED` a single global `AtomicBool`.
- The four tests in `crates/core/main.rs` (the `mod tests` added after `search_parallel`) each call `reset_errored()`, then call `handle_search_error`, then assert on `errored()`.
- libtest runs tests in one binary on parallel threads by default. Suppose `handle_search_error_permission_skip_does_not_set_errored` resets the flag, and `..._default_sets_errored_for_permission` or `..._non_permission_always_sets_errored` then sets it on another thread. The first test's `assert!(!crate::messages::errored())` fails.
- The `assert!(!errored())` right after each reset can fail the same way.
- That makes the tests flaky in CI.
- Also, the tests never exercise the CLI. There's no integration test in `tests/` running `rg` against an unreadable file or directory, which is how this repo tests behavior. Such a test would have caught finding 1.

Basis: argued. That libtest runs these concurrently is its default behavior, not something I ran here.

**4. New flag with no linked issue, and its values are confusing**

The body links no issue and no maintainer request for this feature. Each new flag adds permanent surface that BurntSushi maintains in the man page, completions and docs. Without a prior discussion, a new flag is usually the first thing he pushes back on.

The values also clash with ripgrep's own conventions:
- In ripgrep, a `no` prefix means "turn this off". Here `nopermission` means "suppress more" (a skip) and `permission` means "suppress less" (silence). A user would guess the opposite.
- `--suppress-error=permission` (hide the message, keep exit 2) mostly overlaps with the existing `--no-messages`, which hides error messages and keeps the exit status. It only narrows that to one error kind.
- The doc text, "The only supported value for now is 'permission' related behavior", is a placeholder and doesn't describe the flag.

Basis: argued (design judgment; no issue or maintainer comment is available offline).

### Nits

- **Flag definition is out of order.** `crates/core/flags/defs.rs:155` puts the `SuppressError` definition before `-A/--after-context`. Every other flag definition in the file is in alphabetical order (`after-context`, `auto-hybrid-regex`, `before-context`, …), so it belongs near `StopOnNonmatch`. Basis: read.
- **Zsh completion doesn't offer the values.** `crates/core/flags/complete/rg.zsh` adds `:kind` without the choices. Peers with fixed choices list them, e.g. `:mode:(...)`, so tab-completion offers nothing. Basis: argued (I didn't open the peer lines).
- **Body is incomplete.** The "Changes" section has an orphan bullet group (`handle_search_error()` helper) with no heading, and no CHANGELOG entry is mentioned. Basis: read.

### Lean

- **`handle_search_error` (`main.rs:19-43`):** the `handled` flag plus nested `if let`/`match` can be one `match (err.kind(), suppress)` with three arms (skip → return, silence → `set_errored()`, otherwise → `err_message!`). That saves about 8 lines.
- **Unit tests:** once an integration test covers the real paths, the four unit tests and `reset_errored()` in `messages.rs` aren't needed. That saves about 60 lines.
- **Drafting notes:** `pullrequest.txt` and `purpose.txt` go entirely, 225 lines.

Lean: -290 lines possible
