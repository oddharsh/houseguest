Important: 2, Nit: 1, Pre-existing: 0

I checked the logic and it is correct. The new `has_absolute_parent_rules` flag lets matching skip the absolute-parent loop (`dir.rs:600`) when no ancestor has ignore rules. When it skips, it loses nothing:
- `any_git` is still computed over every parent at `dir.rs:565`.
- The only other thing the skipped loop does is update `saw_git`, which nothing reads after the loop.
- The shadowed `path` is scoped to the `if let`, so the explicit and global matchers at `dir.rs:669-682` still see the original path.
- The cached matchers in `compiled` (`dir.rs:232`) are keyed by the same ancestor chain, so a reused matcher's flag is still right.

The reasons to send it back are the evidence and the wording, not the code.

**Important**

1. **The speed claims can't be checked, and the only base-versus-HEAD data in the body includes a slowdown.** This PR exists only for speed and adds a field to every `IgnoreInner`, so the numbers are the whole case for it. The body (`pr-body.md:5`) cites "warm incremental matching improves 13.4%", "replay allocates or reallocates about half as often", and "the cached ignored-path control is 3.3% slower". None of these benchmarks exist in the repo, and the body gives no command, run count or variance.
   - "Warm-cache walks of the Ruff and uv checkouts improve 1–4%" is the only figure a maintainer could reproduce, and it gives no `rg` invocation or hyperfine output.
   - A 3.3% slowdown on a path where the change adds just one bool check suggests the noise is about as big as the 1–4% gain.
   - Fix: give the exact `rg` commands and hyperfine output (base and HEAD, mean ± σ) for a walk where the root has no ignore rules above it, and either explain the 3.3% slowdown or drop it.
   - Holds if: the "incremental matching"/"replay" harness isn't something the maintainer already has.

2. **The body reads machine-written, against the AI policy.** `AI_POLICY.md:17` says contributors must explain "proposed changes in your own words. This includes the pull request body". `AI_POLICY.md:21` says "Autonomous agents are not allowed to be used for contributing to this project. Pull requests that appear in violation of this will be closed". `CONTRIBUTING.md:6` adds "Contributions not following the AI Policy will be closed."
   - The body is labels from a private harness ("replay", "cached ignored-path control", "warm incremental matching") plus one sentence defending a design decision nobody asked about ("Repository boundaries still affect Git ignore rules, even when the repository has no rules of its own."). It doesn't say why the author cared about this path, and it doesn't mention AI use.
   - Fix: rewrite it by hand, saying what workload prompted the change and how it was measured.
   - Holds if: the contributor used an AI agent to write the PR or its body (I can't tell from the repo).

**Nit**

- **`absolute_parent_repository_without_rules` (`dir.rs:1468-1483`) doesn't test this change.** Its `.gitignore` sits at the walk root, so the local loop at `dir.rs:568` matches it. Its `.git` marker reaches `any_git` through `dir.rs:565`, which the diff doesn't touch. The test passes whether `has_absolute_parent_rules` is always `true`, always `false`, or wired correctly. `absolute_parent` (`dir.rs:1394`) already covers a `.git` marker above the root.
  - The other new test, `absolute_parent_rules_through_empty_directories`, does catch a regression: it fails if the flag isn't set, or isn't carried through `add_child_path` (`dir.rs:453`). Drop the second test.

Lean: -18 lines possible
