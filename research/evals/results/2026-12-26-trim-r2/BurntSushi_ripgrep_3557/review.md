I'd merge the code. The one thing holding it is how the PR body reports performance.

Important: 1, Nit: 0, Pre-existing: 0

**The change is correct.** I traced the new flag through every code path:
- **Skipping the loop changes no result.** It only runs when every absolute-parent matcher is empty, and an empty matcher always returns "no match" (`crates/ignore/src/gitignore.rs:207`). The loop's only other effect is setting `saw_git`, which nothing after the loop at `dir.rs:600–668` reads. The repository check (`any_git`, `dir.rs:565`) is computed over all parents before the gate, so a parent `.git` with no rules still counts. `absolute_parent_repository_without_rules` tests exactly that.
- **The shadowed `path` doesn't leak.** The absolute path is created inside the `if` block (`dir.rs:609`), so the explicit and global matchers at `dir.rs:673` and `dir.rs:678` still get the original `path`, as before.
- **The flag is set right on every route.** The builder root starts it at `false` (`dir.rs:852`). `add_child_path_with_found_ignore_files` copies it from the parent (`dir.rs:453`), and `add_parents` adds to it with `|=` (`dir.rs:246`). Cached ancestors from `compiled` carry the flag for the same ancestor chain, since the cache is keyed by path and the chain for a path is fixed. The only other code that reads absolute parents, `walk.rs:2046`, uses `is_absolute_parent`, which didn't change.

## Important

**Performance claims don't follow the repo's own benchmark reporting rules**

This PR is purely a speed change, so the numbers are its whole case. The body doesn't give them in the form `crates/ignore/benches/README.md` asks for:
- **Named benchmarks.** The body says "warm incremental matching", "replay" and "the cached ignored-path control". The README names cases like `incremental_warm`, `incremental_ignored` and `incremental_ignored_parent`. "Replay" isn't a benchmark anywhere in the repo, outside the Rust sources. A reviewer can't tell which case moved 13.4%, or which one regressed 3.3%.
- **Affinity.** README lines 70–73 say: "Report affinity with results, especially when comparing construction or cached matching costs." The body doesn't give CPU affinity. Its headline number is a cached-matching cost.
- **Per-run results.** README lines 65–67 say to "Alternate baseline and candidate runs, and retain the per-run results instead of relying on a single measurement." The body gives single percentages with no run count or spread.
- **LTO configuration.** README lines 75–81 ask that promising changes be checked both with and without fat LTO. The body doesn't say which build was used.
- **The 3.3% slowdown is unexplained.** The only new work on the hot path is one bool read at `dir.rs:600`, so a 3.3% slowdown on a cached ignored path looks like noise or a setup difference. The body should either show it's noise (per-run data) or explain it.

The fix needs no code change: rewrite the performance paragraph with the exact `cargo +nightly bench -p ignore --bench workloads -- --exact <name>` cases, affinity, LTO setting, and per-run base/HEAD numbers.

Holds if: the maintainers expect contributors to follow `benches/README.md` when reporting results. The file is written as instructions to whoever runs the benchmarks.

## AI policy

There's no ledger, so I can't tell how much of this was autonomous. `AI_POLICY.md` line 21 bans autonomous agents and line 17 requires the body in the contributor's own words. The body is short and doesn't quote AI output. It needs a human who can answer benchmark questions in their own words.

## Lean

There's nothing to trim. The four `is_empty()` checks have no existing helper to replace them, and the two tests each cover a separate cause: rules reaching the root through empty directories, and a repository with no rules.
