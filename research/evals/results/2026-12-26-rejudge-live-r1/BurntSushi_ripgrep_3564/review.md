I'd merge this. The fix is correct and minimal, and it reaches both callers of `file_name`. My only suggestion is to trim the tests.

Important: 0, Nit: 2, Pre-existing: 0
No blocking issues

**What I checked**
- **Correctness of the new check.** `crates/ignore/src/pathutil.rs:155-162` now returns `None` only when the last component is exactly `.` or `..`. Before, any path whose last byte was `.` returned `None`. That made `.foo.` look nameless, so `is_hidden_path_only` (`pathutil.rs:85-91`) said it wasn't hidden. The body's explanation of the cause matches the code.
- **Edge cases.** A trailing slash (`a/b/`) gives `Some("")`, the same as before. Empty, `.`, `..`, `a/.` and `/a/b/..` all still give `None`.
- **Windows.** The non-Unix branch still uses `Path::file_name`. The tests that aren't Unix-only (`file_name_trailing_dot`, `hidden_trailing_dot`) also hold under std's rules: `file_name("a/.")` is `"a"`, which isn't hidden.
- **Regression test.** The walker test `walk.rs:2400-2433` fails on the base code (`.hidden.`, `.hidden..`, `...`, `.dir.` and `.dir./inner` would be listed by default), so it guards the fix.
- **Policy.** `CONTRIBUTING.md` and `AI_POLICY.md` only require following the AI policy (human in the loop, body in your own words, quoted AI text disclosed). The body reads as a person's own explanation, so I have no rule to cite.

**Nits**

1. **The body leaves out the second caller.** `file_name` is also used by `crates/ignore/src/types.rs:275` to match file types. Before, a file like `Makefile.` had no name there. With a type selected it hit `Match::Ignore(Glob::unmatched())`, and with no type selected it hit `Match::None`. Now the name `Makefile.` is matched against type globs, so `rg -tmake` will match it against `Makefile.*`. That's more correct, but it is a user-visible change outside "hidden". One sentence in the body would save the reviewer from finding it themselves.

2. **Too many tests for one cause.** The walker test already catches a regression. In `pathutil.rs`:
   - `file_name_basic` (lines 180-185) tests behavior this PR doesn't change.
   - `hidden_trailing_dot` (lines 208-217) repeats what the walker test checks, one layer down.

   `file_name_dot_components` and `file_name_trailing_dot` are worth keeping, because they pin down the exact boundary this PR moves. The other two can go.

Lean: -16 lines possible (`file_name_basic` and `hidden_trailing_dot`, each with its blank separator line)
