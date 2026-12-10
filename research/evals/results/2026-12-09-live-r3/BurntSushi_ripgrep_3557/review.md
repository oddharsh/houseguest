Important: 1, Nit: 1, Pre-existing: 0

The code is correct. I'd still ask for changes before merging, because the performance numbers can't be checked. That is the only Important finding.

I checked correctness by reading `matched_ignore` (`crates/ignore/src/dir.rs:553-690`). When `has_absolute_parent_rules` is false, every absolute parent has four empty matchers, so the skipped loop could only have returned `Match::None`. The two things the skipped block could have affected outside the loop are unaffected:
- `saw_git` is only read inside that loop.
- `any_git` is computed beforehand from `self.parents()`.

The shadowed `path` is scoped to the `if let` block, so `m_explicit` and `m_global` still see the original path. The flag is carried through `add_child_path_with_found_ignore_files` (line 453). It is also kept on the cached `compiled` inners, so reusing parents across roots (line 232) keeps it correct. Every `IgnoreInner` constructor is covered: lines 446 and 845, the only two.

## Important

**1. The speed claims can't be reproduced and don't follow the repo's own benchmarking instructions** (`pr-body.md:5`)

`crates/ignore/benches/README.md` tells contributors how to report comparisons:
> "For comparisons, use the same compiler, profile, fixture parameters, and CPU affinity for both revisions. Alternate baseline and candidate runs, and retain the per-run results instead of relying on a single measurement."
> "Report affinity with results, especially when comparing construction or cached matching costs."
> "Check promising changes in both configurations [default and fat LTO], especially when small matching benchmarks give inconsistent results"

The body reports bare percentages with none of that:
- "warm incremental matching improves 13.4%": it doesn't name the benchmark. Is it `incremental_warm`, `incremental_warm_deep`, or `incremental_dense_ignore_warm`?
- "the cached ignored-path control is 3.3% slower": which one? `incremental_ignored`, `incremental_ignored_parent`, or `incremental_ignored_nested`?
- "replay allocates or reallocates about half as often": nothing in `benches/` is called "replay", and the body doesn't say how allocations were counted.
- "Warm-cache walks of the Ruff and uv checkouts improve 1–4%": these walks aren't in `workloads.rs`, there's no command and no commit for either checkout, and no LTO run.

The body also has no absolute base/candidate timings, run counts or CPU affinity. The 3.3% regression is stated but not explained. The only added work on that path is one extra field load and branch, so it's either noise or something the contributor should explain. As written, a reviewer can't tell whether 13.4% is a real gain or variance. The undefined "replay" term also reads like a label from the author's own tooling rather than this repo's language. That matters under `AI_POLICY.md`: "you are expected to be able to explain the proposed changes in your own words. This includes the pull request body".

**Fix:** name each benchmark by its `workloads.rs` name. Give base and candidate per-run numbers, the affinity used, and the LTO-configuration result. Drop or define "replay". Either explain the ignored-path regression or show it's within noise.

## Nit

**2. `absolute_parent_repository_without_rules` (`dir.rs:1488-1503`) doesn't test the code this PR changes.** The `.gitignore` sits in `root`, which is added with `add_child`, so it's a non-absolute matcher. `blocked` is matched by the first loop (line 568), and `any_git` is computed before the new gate. The test passes on `base`, and it would also pass with line 600 changed to `if false`.

It does back up the body's sentence "Repository boundaries still affect Git ignore rules". For that, the useful case sits behind the gate: `.git` in one absolute ancestor, with no rules, and a `.gitignore` in a higher absolute ancestor. With git-ignore rules enabled, `blocked` there should not be ignored, which shows `saw_git` still stops lookup at the repository boundary while the absolute-parent loop runs. Either rewrite it to that case or drop it.

`absolute_parent_rules_through_empty_directories` is fine: it fails if the flag stops being carried through `add_child`.

No lean findings. The four-way `is_empty` check appears only once, and there's no existing helper it duplicates (`has_any_ignore_rules` at `dir.rs:475` checks options, not matcher contents).
