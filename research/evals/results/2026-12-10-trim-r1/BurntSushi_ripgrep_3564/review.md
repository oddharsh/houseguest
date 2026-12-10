Important: 1, Nit: 3, Pre-existing: 0

The code change looks correct to me. The single Important finding is about the project's AI policy, not the code.

## Important

**Policy: the PR body has to be in the contributor's own words**

- `pr-body.md` (the whole body). ripgrep's `AI_POLICY.md` (line 17 in the policy sweep) says you must describe "proposed changes in your own words. This includes the pull request body." Line 21 adds: "Autonomous agents are not allowed to be used for contributing to this project. Pull requests that appear in violation of this will be closed, perhaps without notice." `CONTRIBUTING.md` repeats it: "Contributions not following the AI Policy will be closed."
  - This body was drafted by tooling, not written by the contributor. If it goes up as is, BurntSushi can close the PR on policy grounds alone, however good the fix is.
  - The contributor needs to rewrite the body themselves. They also need to be ready to answer review questions personally, without pasting AI replies.
  - Holds if: the contributor posts the drafted body without rewriting it in their own words.

## Nits

1. **The body leaves out a second behavior change.** `file_name` has another caller: `crates/ignore/src/types.rs:275` (`Types::matched`), not just the hidden check.
   - Before the PR, a file such as `foo.` or `x..` returned `None`. With `-t` that meant `Match::Ignore`, and with only `-T` it meant `Match::None`.
   - Now those names are matched against the type globs. For example, a negated type whose glob matches `foo.` will now ignore it.
   - This is arguably a fix too. Still, the body says "is_hidden_path_only then sees no file name" as if hiding were the only effect. One sentence naming the effect on `-t`/`-T` would save the maintainer from finding it himself.

2. **The doc comment at `crates/ignore/src/pathutil.rs:140-141` still has the old wording.** It says "If the path terminates in `.`, `..`, …", which is the same ambiguity that caused this bug. The PR adds an inline comment at lines 157-158 but leaves this one alone. It should say "the final component is exactly `.` or `..`" so the two comments agree.

3. **The tests overlap.** In `pathutil.rs`:
   - `file_name_basic` (lines 180-185) doesn't exercise the changed branch.
   - `hidden_trailing_dot` (lines 208-217) re-checks unit-level what `walk.rs::hidden_with_trailing_dot` already proves end to end.

   The walker test plus `file_name_trailing_dot` and `file_name_dot_components` cover the bug and its edges. Under "one good test per cause", the other two can go.

## Things I checked that hold up

- Paths ending in a slash (`a/`, `/`) give `Some("")` both before and after the change, so behavior there is the same.
- `a/.` and `a/..` still return `None`.
- The unit tests that aren't marked Unix-only should also pass on Windows, where `file_name` goes through `std`.
- The existing test `r2990_trip_over_trailing_dot` (`tests/regression.rs:1502`) goes through globset, not this function, so the change doesn't affect it.

I couldn't run any commands here, so the body's claims that "the tests in the `ignore` crate pass" and that the walker test fails without the fix are untested.

Lean: -15 lines possible
