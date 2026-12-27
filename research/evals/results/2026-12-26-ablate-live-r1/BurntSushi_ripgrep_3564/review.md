Important: 0, Nit: 2, Pre-existing: 0
No blocking issues

I would merge this. The fix is correct and stays inside `file_name`. Before the change, the Unix version of `file_name` (`crates/ignore/src/pathutil.rs:145-163`) returned `None` whenever the last byte was `.`. That was wrong for real names like `.foo.` or `x.`. Now it returns `None` only when the final component is exactly `.` or `..`. The new behaviour matches the non-Unix branch (`path.file_name()`, line 167), which already handled these names correctly. The `path.is_empty()` guard is still needed: without it, `""` would produce `Some("")`. Trailing-slash paths like `a/.b/` return `Some("")`, the same as before. The tests are platform-gated correctly. The `file_name_trailing_dot` and `hidden_trailing_dot` tests aren't Unix-only, and that's fine, because `std` gives the same answers on Windows for those inputs. The walker test exercises the real bug, including a hidden directory whose name ends in a dot.

I couldn't see who wrote the PR body, so I can't say whether the AI policy's "your own words" rule (`AI_POLICY.md:17`) is met. That isn't a finding.

### Nits

**1. The body leaves out that file-type filtering (`-t`/`-T`) also changes on Unix.**
`file_name` has a second caller besides the hidden-file check: `Types::matched` at `crates/ignore/src/types.rs:275`.
- **Before:** a name ending in `.` gave `None`. With a type selected, that meant `Match::Ignore` (`types.rs:277-278`). With no type selected, it meant `Match::None` (`types.rs:280-281`).
- **Now:** the name is checked against the type globs.
- **Concrete cases:**
  - `rg -t license` used to skip a file named `LICENSE.` and now searches it, because it matches `"LICEN[CS]E[.-]*"` at `default_types.rs:136`.
  - `rg -T docker` used to search `Dockerfile.` and now excludes it, because it matches `"*Dockerfile*"` at `default_types.rs:72`.

This is a fix too (Windows already behaved this way), but the title and body describe only hidden files. One sentence in the body would save the maintainer from finding it on their own. A small `types.rs` test would lock it in.

Basis: read

**2. `file_name_basic` (`pathutil.rs` tests) only checks behaviour this PR doesn't change.**
`a`, `a/b` and `/a/b.txt` returned the same results before and after. The lean ladder says "one good test per cause." The bug is already covered by `file_name_dot_components`, `file_name_trailing_dot`, `hidden_trailing_dot` and the walker test, so this test could go.

Basis: read

Lean: -6 lines possible
