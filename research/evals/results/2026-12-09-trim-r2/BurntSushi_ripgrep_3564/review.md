I'd merge this. The fix is correct, it's tested, and the body matches the code.

Important: 0, Nit: 2, Pre-existing: 0
No blocking issues

**What I checked**
- **The fix (`crates/ignore/src/pathutil.rs:152-162`).** The old Unix `file_name` returned `None` for any path whose last byte is `.`, so `.foo.` and `.dir./inner` were never treated as hidden. Now it returns `None` only when the last component is exactly `.` or `..`. The old cases still give `None`: `""`, `"."`, `".."`, `"a/."`, `"a/.."`. A path ending in `/` still returns an empty name, as before. A walk root of `.` or `..` still gives `None`, so it isn't treated as hidden.
- **Callers.** All three still behave correctly: `is_hidden_path_only` (`pathutil.rs:86`), which `is_hidden_entry` and `is_hidden_path` use in `dir.rs:490` and `incremental.rs:379,407`, and `Types::matched` (`types.rs:275`).
- **Windows tests.** `file_name_trailing_dot` and `hidden_trailing_dot` aren't limited to Unix, but they pass on Windows too. There `file_name` uses `std`'s `Path::file_name`, which gives `Some("a.")` and `Some("...")`, and `Some("a")` for `"a/."`. So `!is_hidden_path("a/.")` still holds. The comment at `pathutil.rs:187-188` gets this right.
- **Walker test (`walk.rs:2393-2432`).** `assert_paths` sorts both the expected and the actual lists (`mkpaths` and `walk_collect`), so the order the expected names are written in doesn't matter. The test goes through `is_hidden_entry`, so it really does exercise the fix. It's Unix-only, which matches the body's point that Windows can't create these names.
- **AI policy (`AI_POLICY.md`).** The body explains the cause and the fix plainly and in its own words. Nothing in the diff or the body breaks the policy as far as I can see. Whether a human was in the loop can't be judged from the artifacts.

**Nits**
1. **The body leaves out a second effect: file-type filtering.** `crates/ignore/src/types.rs:275` also calls `file_name`. Before this change, a file named `foo.` returned `None` there. With `-t <type>` selected, that meant `Match::Ignore` straight away, without checking it against the globs at all. Now `foo.` is matched against the type globs. For example, `--type-add 'dots:*.' -tdots` used to skip `foo.` and will now search it. That's arguably also a fix, but the body only talks about hidden files. One sentence saying type matching changes for names ending in `.` would save the maintainer from finding it alone.
2. **Some test lines are redundant.**
   - `file_name_basic` (`pathutil.rs:180-185`) only checks behaviour this PR doesn't change.
   - `hidden_trailing_dot` (`pathutil.rs:208-217`) mostly repeats what `file_name_trailing_dot` plus the walker test already cover. Its one extra is the Windows check through `is_hidden_path`.
   - The walker test is the one that fails without the fix. Together with `file_name_dot_components` and `file_name_trailing_dot`, it's enough.

Lean: -7 lines possible (drop `file_name_basic`)
