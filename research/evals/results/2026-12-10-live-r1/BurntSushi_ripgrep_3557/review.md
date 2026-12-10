I've read the diff, the surrounding `matched_ignore` and `add_parents` code, and the existing cache test. Here's the review.

Important: 1, Nit: 1, Pre-existing: 0

### Important

**1. The speed numbers can't be reproduced, and the body's own control suggests the end-to-end wins are within noise** (`pr-body.md:5`)

This is a pure performance PR, so the numbers are the whole case for merging it. The body names a base (`3fce3b5`) but gives no commands, no benchmark harness and no absolute timings.
- "warm incremental matching" and "replay" don't match anything in the repo's `benchsuite/`, so a maintainer can't rerun them.
- The body reports the "cached ignored-path control" as 3.3% slower. That run goes through the same path, where the only new work is one bool load at `crates/ignore/src/dir.rs:600`, and a single bool check can't explain a 3.3% slowdown. So the measurement noise is about 3%, and the claimed 1–4% gains on the Ruff and uv walks fall inside it.

Only the 13.4% microbenchmark number stands out from that noise, and nothing shows how it was measured.

Fix: post the exact `hyperfine` (or similar) commands and the base and head timings with their variance, for one real `rg` walk and the matching microbenchmark. Then either explain the control regression or rerun until it's gone.

### Nit

**`absolute_parent_repository_without_rules` doesn't exercise the new guard** (`dir.rs` test, diff lines 87–103)
- `any_git` at `dir.rs:565` walks every parent no matter what `has_absolute_parent_rules` is. This test's only root `.gitignore` is matched in the non-absolute loop (`dir.rs:568`).
- So the test passes with or without the `&& self.inner.has_absolute_parent_rules` condition. It only guards a different implementation that might also skip `any_git`.
- That's fine as a check on the body's "repository boundaries" claim, but it isn't a regression test for this change. It could be dropped, or kept with a one-line comment saying what it protects.

### Checked and fine
- **Cache path:** a reused cached parent (`dir.rs:232-238`) carries its own accumulated flag, and later parents inherit it through `add_child_path` (`dir.rs:453`). The existing `absolute_parent_matchers_are_cached_across_roots` test covers a cached parent that has rules.
- **Skipped `saw_git` updates:** the skipped loop only feeds itself. `m_global` and `m_explicit` use the outer `path` and `any_git`, so their results don't change.
- **Flag propagation:** `absolute_parent_rules_through_empty_directories` would catch a missing pass-through via `add_child`, for all four matcher kinds.

The code looks correct. I wouldn't merge it until the performance case holds up.
