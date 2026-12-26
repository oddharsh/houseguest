I've read the diff, the body, the AI policy and both callers of `file_name`. Here's the review.

Important: 0, Nit: 3, Pre-existing: 0
No blocking issues

The fix is right. On Unix, the old `path.last() == Some(&b'.')` arm in `crates/ignore/src/pathutil.rs` sent every name ending in `.` down the "no file name" path, so `is_hidden_path_only` (`pathutil.rs:85-91`) returned false for `.foo.`. The new check at `pathutil.rs:156-161` compares the last component against `.` and `..` exactly. That still covers everything the old arms did: `""`, `"."`, `"a/."`, `"a/.."` and `".."`. A trailing slash behaves as before (`"a/b/"` gave `Some("")` before and still does). The walker test at `walk.rs:2400-2433` would fail if someone put the old arm back. Nothing in the body reads as pasted from a model, and the AI policy has nothing to quote against it.

### Nits

1. **The body leaves out a second behavior change: file-type filtering.** `file_name` has another caller, `Types::matched` at `crates/ignore/src/types.rs:275`. Before this PR, a file named `Makefile.` got `None` there, so `rg -tmake` skipped it (`Match::Ignore(Glob::unmatched())`, line 277-278). Now it matches the `"Makefile.*"` glob (`default_types.rs:170`) and gets searched. The same applies to `Kconfig.` (`default_types.rs:126`), `license.` (`:135`), and any `-T` negation that matches a name ending in `.`. I think the new behavior is also the correct one, but the body says "The cause is `file_name()` … `is_hidden_path_only` then sees no file name" as if hidden detection were the only effect. This maintainer cares about behavior changes reaching users (#3052: "_not_ breaking existing users of ripgrep is way more important"), so add one sentence about `-t`/`-T`.

2. **Tests overlap.** `file_name_basic` (`pathutil.rs:180-185`) only checks behavior this diff doesn't touch. `hidden_trailing_dot` (`pathutil.rs:208-217`) repeats what the walker test already shows end to end. Keeping `file_name_dot_components`, `file_name_trailing_dot` and the walker test would cover the change and the old `.`/`..` contract with less code.

3. **The doc comment now reads loosely.** `pathutil.rs:140` still says "If the path terminates in `.`, `..`", which is the wording that led to the bug in the first place. "If the final component is `.` or `..`" matches the new code. The inline comment at lines 157-158 could then go.

Lean: -16 lines possible (drop `file_name_basic` and `hidden_trailing_dot`, fold the inline comment into the doc comment).

I would merge this. Ideally the body gets the one sentence about types first.
