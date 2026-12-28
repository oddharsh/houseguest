I've finished reading the diff, the callers and the tests, and I'm writing up the review. Bash was denied, so I couldn't build the crate or run its tests.

Important: 0, Nit: 2, Pre-existing: 0
No blocking issues

The fix is correct and stays small. Before the change, the Unix `file_name` at `crates/ignore/src/pathutil.rs:151-162` returned `None` for any path whose last byte was `.`. That turned `.foo.` into "no file name", so `is_hidden_path_only` (`pathutil.rs:85-91`) said it wasn't hidden. The new code compares the last component with `.` and `..` exactly.

I checked the edge cases against the new code:
- `""` still gives `None`.
- A trailing slash such as `a/b/` gives `Some("")`, the same as before.
- `a/.` and `a/..` still give `None`.

**The tests:**
- The walker test uses `assert_paths` (`walk.rs:2287`), which sorts its results and checks both the single-threaded and the parallel walk. That matches the tests around it.
- The Unix-only parts carry `cfg(unix)` with a reason.
- On Windows, the tests that aren't gated only rely on `std`, which treats `a.`, `...` and `..b..` as normal components. `is_hidden_path`'s metadata lookup on a path that doesn't exist fails quietly.

## Nits

1. **The body leaves out a second change users will see: file-type filtering.** The other caller of `file_name` is `crates/ignore/src/types.rs:275-283`. When `file_name` returns `None` and a type is selected, it returns `Match::Ignore`; with no type selected it returns `Match::None`. Before this PR every name ending in `.` took that path:
   - With `-t<type>`, a file like `foo.` was always excluded.
   - `-T` could never exclude it.

   Now `foo.` is matched against the type globs. That is more correct, but it isn't about hidden files. The body says only the hidden check changes; one sentence about the type change would save the maintainer from finding it himself. Basis: read.

2. **The doc comment above the function no longer matches it.** `pathutil.rs:139-141` still says "If the path terminates in `.`, `..`, or consists solely of a root of prefix, this will return `None`." Read literally, that describes the old byte check this PR removes. It should say "final component is `.` or `..`". The comment's "root of prefix" typo, which should be "root or prefix", is older. Basis: read.

## AI policy
`AI_POLICY.md` requires a human in the loop and forbids autonomous agents: "Pull requests that appear in violation of this will be closed". I can't confirm either from the repo. The body is short, specific, and has a hand-checkable repro, so nothing in it reads as pasted AI output. The author should make sure they can explain the change in their own words if the maintainer asks.

## Lean
The tests overlap a little: `hidden_trailing_dot` in `pathutil.rs` and `hidden_with_trailing_dot` in `walk.rs` both cover the hidden check. Each tests a different layer, though, and the walker test is the one that fails before the fix. I wouldn't ask for cuts.

I would merge this once the two nits are addressed, or as-is if the maintainer updates the doc comment himself.
