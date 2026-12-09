Important: 4, Nit: 3, Pre-existing: 0

**Important**

**1. Generated residue committed at the repo root**

- `pullrequest.txt` (new, 210 lines) holds a generated copy of the PR writeup.
- `purpose.txt` (new, 15 lines, no trailing newline) is a raw agent prompt: "I want to: Add a new CLI flag called --suppress-error ... Files to modify: crates/cli/src/args.rs, crates/core/main.rs, crates/searcher/src/searcher/glue.rs ... Add tests".

Neither file belongs in ripgrep's tree. `purpose.txt` also names files the diff never touches (`args.rs`, `glue.rs`), so it misdescribes the change. This is the likeliest reason the PR gets closed without a closer look.

**2. The flag misses permission errors from directory traversal, which the docs and body promise to cover**

- `crates/core/main.rs:157` and `crates/core/main.rs:223` route only `searcher.search` errors through `handle_search_error`.
- Walk errors go through `HaystackBuilder::build_from_result` at `crates/core/haystack.rs:38`. That line still calls `err_message!("{err}")` unconditionally, which prints the message and calls `set_errored()`.
- Case: `mkdir -p d/locked && chmod 000 d/locked && rg --suppress-error=nopermission foo d`. This still prints `rg: d/locked: Permission denied (os error 13)` and exits 2.
- `rg --files --suppress-error=nopermission d` behaves the same, because the `files` and `files_parallel` paths also use `build_from_result`.
- This contradicts the doc text at `crates/core/flags/defs.rs:181` ("not printed and do not cause a non-zero exit status"). It also contradicts the body's claim of coverage for "file traversal and searching".
- An unreadable directory is the most common permission-denied case, so the flag misses the main input it was written for.

**3. Flag design overlaps `--no-messages` and inverts the `--no-` naming convention**

- `crates/core/flags/defs.rs:187` adds the values `permission` and `nopermission`.
- `permission` (PermissionSilence at `crates/core/main.rs:33`) hides the message and still exits 2. Users who just want quiet already have `--no-messages`, which does that for every error class.
- `nopermission` reads like ripgrep's `--no-<flag>` negation, yet it is the more aggressive mode: it hides the message and also drops the error exit status.
- No linked issue asks for any of this. The doc text even says "The only supported value for now is 'permission' related behavior", which concedes a speculative error-class framework with one class.
- The only maintainer comment recorded in `policy.md` (BurntSushi in #3052, 2025-05-19) is about not breaking existing users. For a repo that conservative, a new public flag with no issue behind it needs a design discussion first.

**4. The unit tests race on global state and never check stderr**

- `crates/core/main.rs:266-326` adds 4 tests. Each one calls `crate::messages::reset_errored()` and then asserts on the process-global `ERRORED` AtomicBool (`crates/core/messages.rs:25`).
- `cargo test` runs tests on parallel threads by default. While `handle_search_error_permission_skip_does_not_set_errored` (line 298) sits between its reset and its assert, `handle_search_error_non_permission_always_sets_errored` (line 313) can set `ERRORED`. The skip test then fails, and only intermittently.
- None of the tests checks the property users care about: whether the message reaches stderr.
- The repo's convention for CLI behavior is an `rgtest!` integration test under `tests/`. One there, with a chmod 000 file and a chmod 000 directory, would also have caught finding 2.
- The diff also adds `#[cfg(test)] reset_errored()` at `crates/core/messages.rs:142` only to serve these tests. The module docs at `messages.rs:6-7` say this state is "set at startup time ... and then never changed".

**Nit**

- `crates/core/flags/complete/rg.zsh:202` completes `:kind` with no value list, so zsh can't offer `permission`/`nopermission`. I didn't check how neighboring choice flags in that file list their values.
- The doc sentence "The only supported value for now is 'permission' related behavior" (`defs.rs`, inside `doc_long`) is unclear, because there are 2 values.
- `pr-body.md`:
  - The main.rs bullets under "## Changes" sit under an empty bold label.
  - The body claims "Existing tests pass" with no output shown.
  - It doesn't mention that walker errors are left out (finding 2).

**Lean**

- Delete `pullrequest.txt` and `purpose.txt`: -225.
- `handle_search_error` at `main.rs:19-41`:
  - The `handled` bool plus the nested `if`/`if let`/`match` collapse into one `match (err.kind(), suppress)` with 3 arms.
  - The function-local `use` goes away with a path import.
  - Net: about -10.
- Replace the 60-line racy test module (`main.rs:266-326`) and `reset_errored` (`messages.rs:141-144`) with one `rgtest!` integration test of about 20 lines: about -45.

Lean: -280 lines possible

I wouldn't merge this. Finding 2 alone means the flag doesn't do what its own docs say, and findings 1 and 3 would each stop a review before it gets that far.
