Important: 2, Nit: 1, Pre-existing: 0

**Important**

*Claim doesn't hold: the problem the PR says it fixes didn't exist*

1. `crates/ignore/src/types.rs:367-375` (`TypesBuilder::definitions`) and the body's "makes the output reproducible across runs" / "improves determinism for build systems and CI pipelines". At `base`, `definitions()` already ended with `defs.sort_by(|def1, def2| def1.name().cmp(def2.name()))`, and the line just above it sorts each def's globs. That function feeds both `Types::definitions()` and `rg --type-list`, so the output was already deterministic on every run. The new `test_deterministic_order` (`types.rs:583-599`) shows this itself: it builds from `types()` and expects `["combo","foo","html","js","py","python","rust"]`, and `base` produces that exact order, so the test passes without the change. The only place iteration order actually changes is `select("all")` / `negate("all")` (`types.rs:382`, `types.rs:396`), which push selections in `self.types.keys()` order. Even there, every selection from `all` has the same polarity, so whether a path is whitelisted or ignored stays the same. The only difference is which def `Match::Whitelist(glob)` reports for a file that matches several types (for example `main.py` under `py` and `python`, `types.rs:285-292`). The body doesn't mention that and says "matching behavior is identical". As written, the PR swaps the map type on every `rg` startup (`add_defaults` calls `add` → `entry` once per default glob) with no bug, issue, or user-visible problem behind it. BurntSushi would close this as churn unless the contributor can name a real input whose output was nondeterministic before.

*Contribution policy*

2. `pr-body.md` vs `AI_POLICY.md:15-23`: "you are expected to be able to explain the proposed changes in your own words … This project requires a human in the loop who understands the work produced by AI. **Autonomous agents are not allowed** … Pull requests that appear in violation of this will be closed, perhaps without notice." `CONTRIBUTING.md:8` says the same: "Contributions not following the AI Policy will be closed." The body uses generic wording ("purely organizational", "build systems and CI pipelines"), and its central claim is wrong (finding 1). The test comment also justifies the change with "HashMap iteration quirks" for code that already sorted. Together these make it look like nobody checked the existing `sort_by` before writing the PR, which is exactly what the policy treats as a closing reason. The body should be rewritten by the contributor in their own words. It should say what they observed, or the PR should be withdrawn.

**Nit**

- `types.rs:585-587`: the test comment says it verifies order "regardless of HashMap iteration quirks", but after this PR there's no HashMap in the builder. Also, `let _ = btypes.build().unwrap();` (`types.rs:592`) doesn't affect `definitions()`, which reads `self.types` directly.

**Lean**

- `types.rs:583-599`: the whole new test asserts behavior `base` already had (the removed `sort_by` guaranteed it), so it can be dropped. If it stays, the unused `build()` line goes.
- If finding 1 holds, the whole diff can be dropped.

Lean: -17 lines possible

I wouldn't merge this as it stands.
