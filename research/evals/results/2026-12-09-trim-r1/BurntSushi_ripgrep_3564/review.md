Important: 0, Nit: 1, Pre-existing: 0
No blocking issues

I'd merge this. The fix is right, it's small, and it lives in the one place that causes the bug.

**What I checked**

- **The old check was too broad.** On Unix, `crates/ignore/src/pathutil.rs:file_name` returned `None` for any path whose last byte was `.`. That caught `.` and `..`, but it also caught real names like `.foo.`, `foo.` and `...`. When `file_name` returns `None`, `is_hidden_path_only` (pathutil.rs:85-91) returns false. So dotfiles ending in a dot weren't treated as hidden, and neither was anything under a directory named like that. The new check compares the final component to exactly `.` or `..`, which matches what the doc comment at pathutil.rs:138-141 says the function does.
- **Edge cases behave as before.** `""`, `"."`, `".."`, `"a/."` and `"a/.."` still return `None`. A path with a trailing slash like `"a/"` still returns `Some("")`, as it did before the change.
- **The only other caller is unaffected in practice.** `types.rs:275` (file type matching) now gets a name for files ending in `.` instead of `None`. With a type selected, a file that matches nothing is ignored either way. Without one, a name ending in `.` would have to match a type glob, and I couldn't find a realistic glob that does. So I didn't count this as a finding.
- **Windows.** The non-Unix code is untouched. The tests that aren't marked `cfg(unix)` (`file_name_basic`, `file_name_trailing_dot`, `hidden_trailing_dot`) agree with `std::path::Path::file_name`, which treats only exact `.` and `..` as special. `is_hidden_path("a/.")` on Windows gets `"a"` back from std, so it's still not hidden and the assertion holds. The walker test is correctly Unix-only.
- **Policy.** `AI_POLICY.md` asks for a body written in the contributor's own words and forbids autonomous agents. The body is short and specific, and it shows a reproduction. Nothing in it breaks the policy. A CHANGELOG entry under `TBD` is missing, but the maintainer usually writes those, so it isn't blocking.

**Nit**

- **More tests than the fix needs** (`crates/ignore/src/pathutil.rs:180-185`, `208-217`). The lean guide asks for "one good test per cause." `file_name_basic` only covers names that don't involve the change. `hidden_trailing_dot` repeats what the new walker test `hidden_with_trailing_dot` (walk.rs:2400-2432) already checks from start to finish, with both the default and `hidden(false)` settings. Keeping `file_name_dot_components` and `file_name_trailing_dot` as the unit-level guard, plus the walker test, covers the bug.

Lean: -17 lines possible
