Important: 1, Nit: 2, Pre-existing: 0

The change itself looks correct to me. I'd request changes only on the evidence for the speed claim.

I traced `matched_ignore` (`crates/ignore/src/dir.rs:553-690`). When every absolute-parent matcher is empty, each `.matched()` call in the block at lines 633-666 returns `Match::None`. So skipping the block returns the same result. The `path` shadowed at line 609 is scoped to the `if let`, so `m_explicit` and `m_global` (lines 669-682) still see the original path. `any_git` (line 565) is computed outside the new gate, so repository boundaries still count. The flag stays correct on the cached path: a `prebuilt` entry at line 233 carries the flag from its own chain, and the next `add_child_path` inherits it at line 453.

## Important

**1. The speed claims can't be checked, and the walk numbers look like noise.** This is the class "claim the proof doesn't support". Speed is the PR's only reason to exist, so it needs evidence a maintainer can rerun. Instances, all in `pr-body.md` paragraph 2:

- "warm incremental matching improves 13.4%" and "replay allocates or reallocates about half as often": nothing in the repo is called "incremental matching" or "replay". There's no command, run count, spread, or base/HEAD output. A maintainer has nothing to rerun.
- "Warm-cache walks of the Ruff and uv checkouts improve 1–4%; the cached ignored-path control is 3.3% slower": the control moved 3.3% in the wrong direction. The diff adds one `bool` load per `matched_ignore` call, which can't plausibly cost 3.3%. So run-to-run noise on that machine is at least about 3%, and the 1–4% walk gains sit inside it. Honest wording would be "no measurable change on full walks".

What would settle it: give the harness or exact `hyperfine` commands, run base `3fce3b5` and HEAD back to back with 10+ runs each, and report median and spread for both. A microbenchmark of `Ignore::matched` on a tree with no parent ignore files is the honest place to show the 13.4%. That's the path where line 600 now skips a `PathBuf` join and three prefix strips per file.

## Nits

**2. The second test doesn't exercise any line the diff changes.** `absolute_parent_repository_without_rules` (diff, test at `dir.rs` around line 1468) checks that `td/.git` still turns on `a/b/.gitignore`. That behavior comes from `any_git` at line 565, which sits outside the new gate, so the test passes on base too. It does support the body's second sentence, so keep it if you want. The first test, `absolute_parent_rules_through_empty_directories`, is the real regression test: it fails if the flag stops propagating through `add_child_path` (line 453) or through `add_parents` (line 246).

**3. Harness jargon in the body.** "Replay", "warm incremental matching", and "cached ignored-path control" read like labels pasted from tool output. `AI_POLICY.md` lines 15-16: "you are expected to be able to explain the proposed changes in your own words. This includes the pull request body." One plain sentence per benchmark (what it walks, how many files) fixes this and finding 1 together.

Would merge once the measurements back the claim, or once the claim shrinks to what's measured.

---

### Teaching note

The lens here is **verification costs more than authoring** (lens 3). The 20 lines of code were cheap to check: the equivalence argument above took one read of `matched_ignore`. The 2 sentences of benchmark claims are the expensive part, because nothing in the PR lets a reviewer reproduce them.

Background for the question below. A **test oracle** is whatever tells you an output is right without trusting the code that produced it. For a benchmark, the oracle is the noise floor: a control measurement that shouldn't move. If the control moves by X%, any result smaller than X% can't be told apart from chance.

The same shape shows up in `matched_ignore` itself. The guard at line 600 is only safe because an empty `Gitignore` always returns `Match::None`. That's an invariant of `Gitignore::is_empty` that this diff now depends on without stating it.

### To check yourself

Look at the 2 conditions joined at `dir.rs:600`, `self.inner.opts.parents && self.inner.has_absolute_parent_rules`, and the 4 `is_empty()` calls at lines 246-250 that set the second one.

Suppose a later PR adds a fifth per-directory matcher to `IgnoreInner` (say, a `.rgignore`-style file) and matches it inside the absolute-parent loop at lines 633-666, but doesn't touch lines 246-250. Which input would then give a wrong answer, and would either new test catch it?

Hint: try a tree where the only ignore file above the walk root is the new kind, then ask what `has_absolute_parent_rules` holds when `matched` reaches line 600.
