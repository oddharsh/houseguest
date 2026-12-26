Important: 1, Nit: 0, Pre-existing: 0

The code change is sound. The one blocker is that the performance numbers in the PR body can't be reproduced.

**Correctness (no finding):** I read through it and found no behavior change.
- **Skipped matchers would have matched nothing anyway.** `Gitignore::matched` returns `Match::None` when the matcher is empty (`crates/ignore/src/gitignore.rs:207-209`). So when every absolute parent's four matchers are empty, skipping that block can't change a result.
- **The skipped `saw_git` update didn't matter.** The block also updates `saw_git` (`crates/ignore/src/dir.rs:665`), but nothing reads `saw_git` after that loop.
- **Repository detection is untouched.** `any_git` is still computed over every parent, including the absolute ones (`dir.rs:565-566`). The second new test covers exactly that.
- **No scoping surprise.** The shadowed `path` at `dir.rs:609` only lives inside the skipped block. The explicit-ignore and global matching at `dir.rs:673`/`678` already used the outer `path`.
- **The flag is set everywhere it needs to be.** It builds up correctly: `add_child_path_with_found_ignore_files` copies it from the parent (`dir.rs:453`) and `add_parents` ORs in each new parent's matchers (`dir.rs:246-250`). Cached entries in `compiled` keep the flag for their own ancestor chain, which is identical for the same path. `IgnoreInner` is built in only three places (`dir.rs:446`, `dir.rs:845`, plus the `add_parents` mutation), and all three handle the field.

## Important

### Performance PR: numbers that can't be reproduced, with an unexplained regression

**Where:** `pr-body.md`, paragraph 2

The PR's only reason to exist is speed: there's no behavior change (see above) and no linked issue. Yet the body gives results with no way to reproduce them:

> warm incremental matching improves 13.4% and replay allocates or reallocates about half as often. Warm-cache walks of the Ruff and uv checkouts improve 1–4%; the cached ignored-path control is 3.3% slower.

The problems:
- **No method.** There's no command, harness, `rg` invocation, or `hyperfine` line, and no sample count or variance.
- **Undefined terms.** "Incremental matching", "replay" and "the cached ignored-path control" aren't explained, and none of them name anything in the repo.
- **An unexplained slowdown.** The 3.3% regression on one workload gets no explanation. The added cost is a single bool check at `dir.rs:600`, so a reviewer can't tell from this whether that regression, or the 1–4% gains, are just noise.

A maintainer would ask how this was measured before merging a perf-only change to the `ignore` crate. AI_POLICY.md lines 15-17 also apply: "you are expected to be able to explain the proposed changes in your own words. This includes the pull request body." Jargon from a private harness, like "replay" and "control", is the kind of thing that triggers that question.

**What would settle it:** concrete commands run on base and on HEAD against named checkouts, e.g. `hyperfine 'rg --files' …` in a nested directory whose ancestors have no ignore files. Add a sentence on whether the 3.3% is noise.

Holds if: the contributor has no public command or harness behind these numbers that they planned to share in comments.

Basis: read (the body's paragraph 2 as quoted; `AI_POLICY.md:15-17`; `dir.rs:600`)

## Lean

Nothing to trim. The four-way `is_empty` check, the two-line doc comment and the two tests are each needed. The tests check that the flag carries through child directories and that repository boundaries still apply when the repository has no rules of its own.

I would merge once the body includes a benchmark that can be reproduced.
