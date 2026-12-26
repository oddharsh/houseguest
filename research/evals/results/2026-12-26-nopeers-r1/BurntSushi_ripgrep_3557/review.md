Important: 0, Nit: 1, Pre-existing: 0
No blocking issues

I couldn't run `cargo test` because this environment blocked the command, so everything below comes from reading the code.

**Why the change looks correct**

The PR claims matching behaves the same when no ancestor above the root has rules. It holds:

- **Skipping the block loses nothing.** Skipping the absolute-parent block only matters if one of its matchers could return a match. But `Gitignore::matched` returns `Match::None` right away when the set is empty (`crates/ignore/src/gitignore.rs:207-209`). The flag is true when any of the four matchers is non-empty (`dir.rs:246-250`), and those four are the only ones that block checks (`dir.rs:634-663`).
- **Repository boundaries are unaffected.** `any_git` is still computed from all parents, including absolute ones (`dir.rs:565-566`). The only state the skipped loop would change is `saw_git`, and nothing reads it after the block (`dir.rs:668-680` uses only `any_git`, `path` and `m_explicit`). So the body's sentence about repository boundaries is accurate, and `absolute_parent_repository_without_rules` covers it.
- **The flag reaches every node.** It accumulates down the chain, because `add_child_path` copies it from its parent (`dir.rs:453`) and `add_parents` ORs in each ancestor's own matchers (`dir.rs:246`). Cached prebuilt nodes (`dir.rs:232-238`) are keyed by absolute path, and the ancestors of a path are always the same, so a reused node carries the right flag. Every struct literal sets the field (`dir.rs:453` and `dir.rs:852`).
- **The one outside caller is unaffected.** `walk.rs:2046` only calls `is_absolute_parent()`, which the PR leaves alone.

**AI policy**

The body is short, contains no pasted AI output, and doesn't conflict with `AI_POLICY.md`. Nothing in the diff or the body tells reviewers to do anything.

## Nits

1. **The body's benchmarks can't be reproduced or checked against noise** (`pr-body.md:5`). The PR exists only for speed, but "warm incremental matching" and "replay" don't name any benchmark in the repo or any command, and the body gives no run counts or variance.
   - The numbers point both ways: walks of real checkouts improve 1–4%, while the "cached ignored-path control" is 3.3% slower.
   - The added cost on that path is one `bool` load (`dir.rs:600`), so the 3.3% slowdown is probably noise. In that case the 1–4% walk gains may be within noise too.
   - The maintainer will want the commands, for example `hyperfine` runs of `rg --files` at base and HEAD, so they can reproduce the gain and judge whether it's real.

   Basis: read

## Lean

The four `is_empty()` checks and the inherited flag are the smallest way to avoid repeating the parent walk on every match. Doing the check inside `matched_ignore` instead would add work to every call, which defeats the point.

The two tests (about 50 lines) also pass on base, since behavior doesn't change. They guard against the flag failing to propagate, which is the one new way this change could break, so they're worth keeping. I found nothing to cut.

I'd merge this once the benchmark commands are in the body.
