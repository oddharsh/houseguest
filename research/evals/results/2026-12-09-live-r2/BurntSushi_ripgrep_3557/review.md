**Important: 1, Nit: 0, Pre-existing: 0**

The code change is correct. The only blocker is that the performance numbers that justify it can't be checked.

I checked these things in the code:
- `has_absolute_parent_rules` is set to false in the builder (`dir.rs:852`) and carried from parent to child at `dir.rs:453`.
- Each absolute parent ORs in its own four matchers at `dir.rs:246-250`. Using `|=` means an empty directory between the rules and the walk root doesn't reset the flag.
- Cached parents from `compiled` keep the flag. That's safe because the cache key is the parent path, so the ancestors are always the same.
- Skipping the absolute-parent loop at `dir.rs:600` only skips updates to `saw_git`, and nothing reads `saw_git` after that loop.
- `any_git`, `m_global` and `m_explicit` don't depend on the flag, so the repository-boundary behaviour the body describes holds.
- `walk.rs:2046` is the only other place that looks at absolute parents, and it doesn't use this path.
- `absolute_parent_rules_through_empty_directories` would catch a regression: it fails if `|=` becomes `=`, or if line 453 stops passing the flag down.

### Important

**1. The speed claims don't follow the repo's own benchmark guide, and the numbers given can't be told apart from noise.**

The whole reason for this change is speed, so this is the finding most likely to get it sent back.

- **The guide's rules.** `crates/ignore/benches/README.md:65-67` says: "Alternate baseline and candidate runs, and retain the per-run results instead of relying on a single measurement." Lines 72-73 say: "Report affinity with results." Lines 75-77 say: "Check promising changes in both configurations" (fat LTO and no cross-crate LTO).
- **What the body gives instead.** It names no benchmark, no command, no CPU affinity, no LTO setting and no per-run results. It only gives single percentages.
- **Terms nobody can map to a benchmark.** "Warm incremental matching", "replay allocates or reallocates about half as often" and "the cached ignored-path control" don't match any benchmark name in `benches/workloads.rs`. The word "replay" doesn't appear anywhere in `crates/ignore`.
- **Gains the same size as the loss.** The body reports a 1–4% gain on walks and, next to it, a 3.3% slowdown on the "cached ignored-path control". On this evidence those are the same size. A reviewer can't tell whether the walk gains are real or whether the slowdown is a real cost, perhaps from `IgnoreInner` getting bigger.
- **The guide's own controls for this change aren't reported.** Line 40 says `walk_dense_ignore_*` provides "a control for optimizations that skip directories without rules", which is exactly what this change does. Line 44 says `walk_multiple_roots_*` covers "parent-matcher reuse". The body reports neither.
- **AI policy.** `AI_POLICY.md` expects contributors "to be able to explain the proposed changes in your own words. This includes the pull request body". Harness terms with no definition, like "replay" and "control", read like tool output pasted into the body.

**Fix:**
- Name each benchmark with `--exact`.
- Post alternating base and HEAD runs for `incremental_warm`, `incremental_ignored*`, `walk_dense_ignore_*` and `walk_multiple_roots_*`, with affinity and both LTO configurations.
- Either explain the 3.3% slowdown or show that it's noise.
- Drop the Ruff and uv checkout numbers unless they come with the same base-versus-HEAD detail.

### Lean

The added logic is about 10 lines. I found nothing to cut:
- No helper in `crates/ignore/src` already checks "all four matchers are empty". The only `matcher.is_empty()` calls are the new ones at `dir.rs:247-250`.
- The two tests cover separate things: the flag propagating through empty directories, and git boundaries when there are no rules.

I'd merge the code as it is once the benchmark evidence is posted.
