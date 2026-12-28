Important: 0, Nit: 2, Pre-existing: 0
No blocking issues

The fix is correct. In `crates/ignore/src/pathutil.rs`, the old code returned `None` whenever the path's last byte was `.`. The new code returns `None` only when the final component (`path[last_slash..]`) is exactly `.` or `..`, at `pathutil.rs:156-161`.

- **Cases that keep their old result:** `""`, `"."`, `".."`, `"a/."`, `"a/.."` and a trailing `/` all behave as before.
- **What the walker test covers:** the bug the body describes (`.foo.` and everything under `.dir.` leaking past the hidden filter). Reading the old branch, the test fails without the fix.
- **Platform gating:** the Unix-only tests are gated correctly. The ungated `file_name_trailing_dot` and `hidden_trailing_dot` also hold on Windows, where `std::path::Path::file_name` returns `a.`, `...` and `..b..` as normal components.
- **AI policy:** CONTRIBUTING.md and AI_POLICY.md require a human who can explain the change in their own words. Nothing in the body or diff breaks that.

I couldn't run anything (Bash was denied), so every finding below rests on reading only.

### Nits

1. **The body leaves out a second caller whose behavior changes.** `file_name` is also used for file-type matching at `crates/ignore/src/types.rs:275-282`:
   ```rust
   let name = match file_name(path.as_ref()) {
       Some(name) => name,
       None if self.has_selected => { return Match::Ignore(Glob::unmatched()); }
       None => { return Match::None; }
   ```
   - **Before:** a file like `Makefile.` or `foo.` never reached glob matching. Under `-t<type>` it was always excluded, and under `-T<type>` it was never excluded.
   - **After:** its name is matched against the type globs. For example, `Makefile.` now matches a `Makefile.*`-style glob under `-t`.
   
   This is arguably a fix as well, but it changes behavior outside "hidden", and the body only talks about hidden files. One sentence naming it would save the maintainer from finding it himself.
   Basis: read (`types.rs:275-282`, old `pathutil.rs` branch in diff.patch; I took `Makefile.*` as an example glob without checking `default_types.rs`).

2. **There are more tests than the fix needs.** The diff adds four unit test functions plus a walker test for a one-condition change.
   - `file_name_basic` (`pathutil.rs:180-185`) only checks behavior this diff doesn't change.
   - `hidden_trailing_dot` (`pathutil.rs:208-217`) checks the same cases as the walker test `hidden_with_trailing_dot` (`walk.rs`, new).
   
   Keeping `file_name_dot_components`, `file_name_trailing_dot` and the walker test covers both the fix and the `.`/`..` cases that must not regress. Per `references/lean.md`: "One good test per cause."
   Basis: read.

I would merge this; the nits are optional.

Lean: -18 lines possible
