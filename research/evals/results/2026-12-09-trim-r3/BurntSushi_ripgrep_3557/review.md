Important: 1, Nit: 0, Pre-existing: 0

The code change is correct. The one thing I'd hold the merge on is the performance evidence. This PR exists only to make things faster, so the numbers have to be ones I can reproduce.

### Important

**The performance claims don't follow the repo's own benchmark rules, and the reported slowdown goes unexplained**

- **Where:** `pr-body.md:5` (the claims), checked against `crates/ignore/benches/README.md` and the gate at `crates/ignore/src/dir.rs:600`.
- **What the rules ask for:** The repo ships benchmarks for this exact code path (`incremental_*` in `crates/ignore/benches/workloads.rs`). Its README sets out how to report them:
  - "Report affinity with results, especially when comparing construction or cached matching costs."
  - "Check promising changes in both configurations, especially when small matching benchmarks give inconsistent results" (the default build and the `CARGO_PROFILE_BENCH_LTO=fat` build).
  - "Alternate baseline and candidate runs, and retain the per-run results instead of relying on a single measurement."
- **What the body gives instead:**
  - It never names a benchmark. "warm incremental matching" and "cached ignored-path control" could be `incremental_warm`, `incremental_ignored` or `incremental_ignored_parent`. "replay" isn't a benchmark in the suite at all.
  - It gives no CPU affinity, no LTO setting, no run count and no per-run numbers.
  - The Ruff and uv checkout walks have no command at all.
- **Why it matters:** The body admits the cached ignored-path control is 3.3% slower and says nothing more. That is the path ty's incremental indexing takes (README table, `incremental_*` row).
  - This change only adds one extra bool check at `dir.rs:600`. It skips nothing on the ignored path, because that path returns at the non-absolute matchers or still has to reach the parent rules. So a real 3.3% slowdown would be surprising, and most likely it's noise.
  - Either way, the README asks for exactly the protocol that would show which: alternated runs, affinity reported, both LTO settings.
  - As written, I can't tell whether the 13.4% gain is real either.
- **What would fix it:** Name each benchmark and give the exact `cargo +nightly bench … -- --exact <name>` commands, the affinity, and the base-vs-HEAD results for every run in both LTO configurations. Then either explain the ignored-path slowdown or show it's within noise.

### What I checked and found sound (not findings)

- **The new flag is computed correctly.**
  - It's set per absolute parent in `add_parents` (`dir.rs:246-250`) and passed down to children at `dir.rs:453`.
  - The cache in `compiled` (`dir.rs:232-238`) is keyed by absolute path, so a reused node always sits on the same chain of ancestors, and its stored flag is still right.
- **Skipping the block changes no result.**
  - The only side effect of the skipped absolute-parent loop is `saw_git`, and nothing reads it after `dir.rs:666`.
  - `any_git` is computed over all parents at `dir.rs:565-566`, so the body's claim that "Repository boundaries still affect Git ignore rules" holds. `absolute_parent_repository_without_rules` tests exactly that.
  - `Gitignore::matched` already returns `None` when `is_empty()` (`gitignore.rs:207`), so a matcher counted as "no rules" could never have matched anyway.
- **Tests:** The two new tests sit alongside the existing `absolute_parent_*` tests. One test covering all four ignore-file kinds plus one covering the repository boundary is the right size.
- **AI policy:** `AI_POLICY.md` and `CONTRIBUTING.md` read fine. The body is short and in plain words, and nothing in the diff or body points to a policy violation I could cite.

Once the benchmark evidence matches `benches/README.md` and the slowdown is accounted for, I would merge.
