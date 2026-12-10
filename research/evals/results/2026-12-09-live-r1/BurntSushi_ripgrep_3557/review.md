Important: 1, Nit: 1, Pre-existing: 0

I checked the code change and found nothing wrong with it. The flag is set only on absolute parents in `add_parents` (`dir.rs:246-250`). It is passed down to every child in `add_child_path_with_found_ignore_files` (`dir.rs:453`), and the gate at `dir.rs:600` only skips a loop that couldn't match anything anyway. The `saw_git` updates inside that loop (`dir.rs:665`) are never read after the loop. The `explicit_ignores` and global-gitignore matching (`dir.rs:669-679`) use the outer `path`, not the shadowed absolute one, so skipping the block leaves them alone. `any_git` (`dir.rs:565`) still walks the whole parent chain, so a `.git` above the root still turns on Git rules. The new tests are good. `absolute_parent_rules_through_empty_directories` loops over all four matcher kinds and checks two levels below the root. It would fail if the flag weren't passed to children or if any of the four `is_empty()` checks were dropped.

The only blocker is the speed evidence, and since speed is the PR's whole reason to exist, that blocks it.

## Important

**1. The speed claims don't follow the benchmark guide in `crates/ignore/benches/README.md`, and the slowdown they report isn't explained.**

- `crates/ignore/benches/README.md:65-67` says: "For comparisons, use the same compiler, profile, fixture parameters, and CPU affinity for both revisions. Alternate baseline and candidate runs, and retain the per-run results instead of relying on a single measurement."
- `README.md:72-73` says: "Report affinity with results, especially when comparing construction or cached matching costs."
- `README.md:75-77` says to check "promising changes in both configurations" (default and fat LTO).

The body (`pr-body.md:5`) gives only percentages ("13.4%", "1–4%", "3.3% slower"). It has:
- no benchmark names or commands
- no baseline or candidate times
- no per-run results
- no CPU affinity
- no LTO setting

It does say "warm incremental matching", which presumably means `incremental_warm`, but it never says which other `incremental_*` cases ran.

Also:
- "the cached ignored-path control is 3.3% slower" is left unexplained. The diff only adds one bool test before work that is now skipped. So either this is noise, which the missing per-run data can't rule out, or something real got slower. Both are reasons to ask for the data.
- The "walks of the Ruff and uv checkouts" can't be reproduced from anything in the repo.

Fix: name each benchmark (`--exact incremental_warm`, `incremental_ignored_parent`, …). Report baseline and candidate times with the per-run spread, the affinity, and results under both the default and `CARGO_PROFILE_BENCH_LTO=fat`. Either explain the 3.3% or show it's within noise.

## Nit

**2. "replay allocates or reallocates about half as often" (`pr-body.md:5`) uses a term nothing defines.** Neither the bench README nor the code mentions a "replay", so a reader can't tell what was counted or how. Say which benchmark or tool produced the allocation count, or drop the sentence.

I'd merge this once finding 1 has real numbers behind it; the code itself is ready.
