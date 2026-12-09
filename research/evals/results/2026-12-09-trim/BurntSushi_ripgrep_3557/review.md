Important: 1, Nit: 2, Pre-existing: 0

## Important

**The performance claims can't be checked, and the body's own control suggests the walk gains are noise**

- `pr-body.md:5`. This PR changes no behavior. The only reason to merge it is the speedup, so the numbers are the whole case for it, and the body gives none of what a reviewer needs to re-run them:
  - **No harness.** "Warm incremental matching" and "replay" aren't defined, and there's no command for either. Nothing in the repo is called "replay," so a maintainer can't tell what was timed.
  - **No run count or spread.** The body gives no median, no run count and no variance, for either base or HEAD.
  - **A control slower than the change it controls.** The body reports a "cached ignored-path control" that ran 3.3% slower. That's either a real regression on cached paths, which the body doesn't explain, or about 3% of run-to-run noise. If it's noise, the "1–4%" walk improvements on Ruff and uv sit inside it.
- Why it holds the merge: the diff adds a field to `IgnoreInner` that has to be set correctly at 3 construction sites (`dir.rs:246`, `dir.rs:453`, `dir.rs:848`). It also adds a second condition to the guard at `dir.rs:600`. A maintainer pays that upkeep for good, so they'll ask for a benchmark they can run themselves before taking it.
- What would clear it:
  - A command a reviewer can run, base and HEAD back to back, 10+ runs each, with median and spread.
  - An explanation of the 3.3% control result, or the honest framing: the gain is measurable on matching-heavy workloads and inside the noise on whole walks.

## Nits

- **The tests pass on base too.** `dir.rs:1436` and `dir.rs:1488` pass with or without this PR. That's expected for a pure optimization, and they do pin the two cases the skip could break: rules in a distant ancestor across empty directories, and a `.git` boundary with no rules of its own, which still sets `any_git` at `dir.rs:565`. The body could say they're equivalence guards, so a reviewer doesn't hunt for the red.
- **The field comment slightly overstates what's skipped.** The comment at `dir.rs:136` says the flag lets matching skip "rewriting the candidate path." It also skips the whole absolute-parent loop at `dir.rs:633`. Of the 2, the path join at `dir.rs:609` is what allocates, so the comment names the part that matters. I'd leave it.

## What I checked, and why the logic holds

The skip gives the same results as base whenever the flag is false:

- **The absolute-parent loop has no effect when every matcher in it is empty.** Each `matched` call returns `None`, and `saw_git` from that loop only gates matchers inside the loop itself. `any_git` is computed separately over every parent at `dir.rs:565`, so the boundary still counts, as the body says.
- **The shadowed `path` stays inside the block.** The `let path = ...join(...)` sits inside the `if let`, so the explicit-ignore and global matchers at `dir.rs:669` and later still see the original path.
- **The flag propagates correctly.** It's sticky with `|=` at `dir.rs:246` and copied to children at `dir.rs:453`. A cached prebuilt parent at `dir.rs:233` carries the value from its own ancestor chain, which is the same chain for every root that reaches it.
- **A rules file with only comments correctly counts as empty.** `Gitignore::is_empty` reports no globs, and matching against no globs returns `None` anyway.

For the AI policy, I couldn't find a concrete violation. The body is short, in plain prose, and doesn't quote any AI output.

Would not merge until the benchmark is reproducible.

## Teaching note

This review leans on lens 3, verification costs more than authoring. Every claim in this PR is a number, so the oracle is the benchmark: a measurement anyone can re-run and that doesn't depend on trusting the author.

The correctness side has a stronger oracle available: a differential test. You run 2 implementations on the same seeded, generated inputs and compare their outputs; any input where they disagree becomes a pinned test case. Here, the 2 implementations are `matched_ignore` with the skip and without it, run over random directory trees and random ignore files.

The same shape shows up in any "skip work when the result is known to be empty" change. A fast-path in a cache lookup is one example.

**To check yourself**

The skip is safe because of a condition: when the flag is false, every matcher the absolute-parent loop would visit is empty. Look at the 4 matcher fields the flag checks at `dir.rs:247-250`. Then look at the 4 matchers the loop at `dir.rs:633-666` actually consults.

If a later PR added a fifth per-directory matcher to that loop and forgot to add it to the flag, which test in this diff would catch it, and why?

Hint: check which ignore file names the first test loops over, and ask whether a new file name would appear in that list.
