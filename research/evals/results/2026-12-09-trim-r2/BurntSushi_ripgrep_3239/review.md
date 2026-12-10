I'd request changes on this PR. There are six blocking problems. The worst is that the flag misses the most common way a "Permission denied" error actually shows up.

Important: 6, Nit: 3, Pre-existing: 0

### Important

**1. Two files that aren't part of the change are committed: an AI prompt and a draft PR description** (`purpose.txt:1-15`, `pullrequest.txt:1-210`)
- `purpose.txt` is the instructions the author gave a code generator ("I want to: Add a new CLI flag… Files to modify: crates/cli/src/args.rs… Add tests"). It names `crates/cli/src/args.rs`, which doesn't exist in this tree.
- `pullrequest.txt` is a second, 210-line PR description. It doesn't agree with `pr-body.md`.
- Neither belongs in the repo root. Both would ship in the crate.
- Together they show the PR was generated from a prompt and not checked before opening. BurntSushi has pushed back on AI use in issues and PRs (see `policy.md`); that is the policy in practice even with no written rule.

**2. The flag does nothing for permission errors that happen while walking directories**
- **Where:** `handle_search_error` (`crates/core/main.rs:19-42`) is only called from the two `searcher.search` error arms (`crates/core/main.rs:157`, `crates/core/main.rs:223`).
- **What's missed:** Errors from the directory walker go through `HaystackBuilder::build_from_result` (`crates/core/haystack.rs:38`). That calls `err_message!("{err}")` directly, and the PR doesn't touch it.
- **Case:** `mkdir -p t/locked && chmod 000 t/locked && rg foo t --suppress-error=nopermission` still prints `rg: t/locked: Permission denied (os error 13)` and still exits 2.
- **Claim vs code:** An unreadable directory is the usual way people hit this error. The body says the flag controls errors "during file traversal and searching", but only the searching half is done.
- **Same gap in `--files` mode:** it uses the same `build_from_result` path, so it isn't covered either.

**3. The new unit tests race on a process-wide flag and will fail at random** (`crates/core/main.rs:265-323`, `crates/core/messages.rs:142`)
- **The race:** `ERRORED` is one `static AtomicBool` for the whole process (`crates/core/messages.rs:25`). `cargo test` runs tests on several threads at once by default, and each of the four tests does reset → act → assert on that same flag.
- **Case:** `handle_search_error_permission_skip_does_not_set_errored` resets the flag. Meanwhile `handle_search_error_default_sets_errored_for_permission` (or the NotFound test) sets it. The skip test then fails at `assert!(!crate::messages::errored())`.
- **The reverse also happens:** one test's `reset_errored()` can land between another test's call and its `assert!(errored())`.
- **Effect:** CI will fail some runs and pass others.
- **Coverage:** No integration test in `tests/` runs the actual binary to check exit status or stderr. Those are the only things the flag changes for users.

**4. The flag ignores a comment in the file it edits** (`crates/core/main.rs:34`; rule at `crates/core/messages.rs:133-136`)
- The doc comment on `set_errored` says: "Callers should not use this directly. Instead, it is called automatically via the `err_message` macro."
- The `PermissionSilence` arm calls `crate::messages::set_errored()` directly. A simpler route exists that follows the rule: make `nopermission` the only special case, and leave silencing to the `message!`/`err_message!` macros and `messages()`.

**5. A new CLI flag with no linked issue, and its `permission` mode repeats `-s/--no-messages`**
- **No issue:** The PR body links no issue. `.github/ISSUE_TEMPLATE/feature_request.md` says to describe the behavior and motivation in an issue, and invites opening a PR directly only for file-type changes: "If you're requesting the addition or change of default file types, please open a PR." Adding a flag is a long-term commitment the maintainer decides on in an issue first.
- **Overlap:** `--suppress-error=permission` hides the message but keeps exit status 2. `--no-messages` already does exactly that for all such errors: `err_message!` always calls `set_errored()`, and `message!` checks `messages()` (`crates/core/messages.rs:79-87`). So only `nopermission` adds new behavior.
- **Naming:**
  - `nopermission` reads like the negation of `permission`, the `--no-foo` convention ripgrep uses everywhere, but it's actually the stronger version of it.
  - The flag can't be undone by a later argument (there's no `--no-suppress-error`). Other ripgrep flags can be reversed that way, which matters when one comes from a config file.
  - The docs say "The only supported value for now", which promises a design nobody agreed on.

**6. The PR body promises more than the code delivers** (`pr-body.md:3,7`)
- It says the flag handles errors "during file traversal and searching" and that `nopermission` means "exit code unaffected". Because of finding 2, both are false for unreadable directories.
- It says "Existing tests pass" but gives no command or output.
- It doesn't mention the two stray files from finding 1.

### Nits
- **zsh completion doesn't list the values** (`crates/core/flags/complete/rg.zsh:202`):
  - It uses `:kind` with no list, so tab completion offers nothing. Compare `--sort=` at `rg.zsh:253`, which lists its choices.
  - It sits in the `(messages)` group, so zsh treats it as mutually exclusive with `--no-messages`/`--messages`, which the code doesn't enforce.
- **The flag is out of alphabetical order in `defs.rs`** (`crates/core/flags/defs.rs:155-213`): it's defined first, ahead of `AfterContext`. The flags in this file are defined in alphabetical order, so it belongs near `StopOnNonmatch`.
- **No `CHANGELOG.md` entry:** user-facing features get a `FEATURE #NNNN` line there (e.g. `CHANGELOG.md:25`).

### Lean
- **Remove the two stray files:** `purpose.txt` and `pullrequest.txt` (−225 lines).
- **Simplify `handle_search_error`** (`crates/core/main.rs:19-42`): the `let mut handled` flag plus nested `if let`/`match` can become one `match (err.kind(), suppress)` with an `_ => err_message!(…)` arm, or a single early return for `PermissionSkip` (about −10 lines).
- **Drop the extra `HiArgs` accessor:** `HiArgs::suppress_error()` together with its field duplicates `LowArgs` for a single use.
- **Drop the `binding` temporary in `update()`:** `convert::str(&v.unwrap_value())?` does the same job.

Lean: -235 lines possible
