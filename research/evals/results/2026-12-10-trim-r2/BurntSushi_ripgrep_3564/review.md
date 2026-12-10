Important: 0, Nit: 2, Pre-existing: 0
No blocking issues

The fix is correct and stays small. On Unix, `file_name()` now returns `None` only when the last component is exactly `.` or `..`. Before, it did that for any path ending in a dot. With the change it behaves like `std::path::Path::file_name` (what non-Unix builds already use) on every input the tests cover. Paths ending in `/` behave as before: `"a/"` still gives `Some("")`. I checked every caller of `pathutil::file_name`, and there are only two:

- **`is_hidden_path_only`** (`crates/ignore/src/pathutil.rs:86`). This is the fix the PR describes. It reaches both `is_hidden_entry` (`dir.rs:490`) and `is_hidden_path` (`incremental.rs:379`, `:407`).
- **`Types::matched`** (`crates/ignore/src/types.rs:275`). See the first nit.

I didn't find a peer check that the new path skips. The AI policy (`AI_POLICY.md`, linked from `CONTRIBUTING.md`) asks for the body in the contributor's own words and for a human in the loop. Nothing in the diff or body breaks that rule as far as I can tell.

### Nits

1. **The body leaves out a second change in behavior: file-type matching.** At `crates/ignore/src/types.rs:275`, `Types::matched` calls the same `file_name()`.
   - **Before:** on Unix, a file whose name ends in `.` got `None`. That meant `Match::None`, or `Match::Ignore` when `-t` is used.
   - **After:** the name is checked against the type globs.
   - **Example:** a file named `Makefile.` now matches the `make` type's `Makefile.*` glob (`default_types.rs:170`), and `Kconfig.` matches `Kconfig.*` (`:126`). So `rg -t make` now lists `Makefile.`, and `rg -T make` now hides it.

   This is arguably the right result, and it's what Windows already does. Still, the body should say so in one sentence, so the reviewer doesn't find it on their own.

2. **The unit tests partly repeat each other and the walker test.**
   - `hidden_trailing_dot` (`pathutil.rs:208-217`) checks the same hidden or visible outcome that `walk.rs`'s `hidden_with_trailing_dot` checks end to end.
   - `file_name_basic` (`pathutil.rs:180-185`) tests behavior the PR doesn't change.

   `file_name_trailing_dot` plus `file_name_dot_components` plus the walker test cover the cause and its edge cases.

Lean: -16 lines possible (drop `file_name_basic` and `hidden_trailing_dot`).

I would merge this, ideally with the body updated to mention the file-type change.
