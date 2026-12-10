Important: 3, Nit: 1, Pre-existing: 0

**Important**

1. **The bug the PR "fixes" doesn't exist. Output was already deterministic.**
   - **Where:** `crates/ignore/src/types.rs:367-375`, the `definitions()` function.
   - **What base does:** it ended with `defs.sort_by(|def1, def2| def1.name().cmp(def2.name()))`, the line this diff deletes. Its doc comment, kept by the diff, already says "Definitions and globs are sorted." Every caller of `definitions()` (including `build()` at :323, which feeds `Types::definitions()`) already got name-ordered output on every run.
   - **What the swap changes:** the map key is the name, set by `add()` at :420-424. So `BTreeMap` order gives exactly the same sequence the sort produced, and the output is unchanged.
   - **Body claims with nothing behind them:** the title says "fix", and the body says the change "makes the output reproducible across runs" and "improves determinism for build systems and CI pipelines". No input gives a different order on base. No issue is linked and no reproduction is given.
   - **Speed:** "eliminates redundant sorting operations" is a speed claim with no measurement. It sorts a few hundred entries once per `build()`, and every `add()` now pays for a `BTreeMap` insert instead.
   - **Verdict:** as written, this is a refactor that doesn't change behavior, presented as a fix. I'd close it.

2. **The new test passes on base, so it catches nothing this PR changes.**
   - **Where:** `crates/ignore/src/types.rs:584-598`, `test_deterministic_order`.
   - **Why it passes on base:** base's `definitions()` already sorted by name, so the expected list `["combo","foo","html","js","py","python","rust"]` came out the same before this diff.
   - **Its comment is stale on arrival:** it says "regardless of HashMap iteration quirks", but after this diff the file has no `HashMap`.
   - **What it checks:** it calls `btypes.build()` and throws the result away (`let _ =`), then asserts on the builder's `definitions()` rather than the built `Types::definitions()`. It doesn't test what its name says.

3. **The PR text reads as AI-written, which the AI policy forbids.**
   - **Rule:** `AI_POLICY.md:15-18` says: "If you are opening a pull request, you are expected to be able to explain the proposed changes in your own words. This includes the pull request body". `CONTRIBUTING.md:8` says: "Contributions not following the AI Policy will be closed."
   - **Instances:**
     - `pr-body.md:3-5`: "purely organizational — the matching behavior is identical", and "improves determinism for build systems and CI pipelines". The second is a generic benefit tied to no real case.
     - The test comment at `types.rs:585-587` names a `HashMap` that the same diff removed.
   - Together with finding 1 (a "fix" for behavior that wasn't broken), this matches what `AI_POLICY.md:21-23` says is closed "perhaps without notice".

**Nit**

- **The one real behavior change goes unmentioned, and it contradicts "matching behavior is identical".**
  - **Where:** `select("all")` and `negate("all")` at `types.rs:382` and `:396` push one selection per type, in `self.types.keys()` order.
  - **Before:** with `HashMap` that order was random for each process.
  - **After:** it is alphabetical. `matched()` at :284-288 takes the last matching selection's `def`. So for `rg -tall` on `main.py`, which both `py` and `python` match, the `def` inside the returned `Glob` was arbitrary and is now always `python`. Whitelist vs. ignore doesn't change, but which type gets reported does.
  - **Fix:** if this is the point of the PR, the body should say so and the test should check it. As written, it doesn't.

Lean: -19 lines possible. Dropping the PR loses nothing, because base already returns definitions sorted.
