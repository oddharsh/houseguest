I've read the diff, the body, the AI policy and `types.rs`. Here's the review.

Important: 2, Nit: 1, Pre-existing: 0

**Important**

*The PR's stated reason is wrong, and the change it really makes is neither named nor tested*

1. **`crates/ignore/src/types.rs:367-375`: the body says the change "makes the output reproducible across runs." The output was already reproducible.**
   - At base, `definitions()` collected the `HashMap` values and then ran `defs.sort_by(|def1, def2| def1.name().cmp(def2.name()))`. That is the line this diff deletes.
   - Each `FileTypeDef.name` equals its map key (`add`, line 420-424). So iterating a `BTreeMap` gives exactly the order the deleted sort gave.
   - Both callers see the same order before and after: `build()` (line 323) and `rg --type-list` (`crates/core/main.rs:332`).
   - The new `test_deterministic_order` (lines 583-598) passes on base unchanged. It guards nothing, and its comment ("regardless of HashMap iteration quirks") describes a problem that didn't exist.
   - Without a linked issue or a failing case, this is a no-op churn PR whose description misstates what the code did. That is the likeliest reason to close it.

2. **`crates/ignore/src/types.rs:380-403`: the one behavior that does change goes unmentioned and untested.**
   - `select("all")` and `negate("all")` iterate `self.types.keys()` to push selections. At base, that order was random per process (`HashMap` with `RandomState`).
   - `Types::matched` (line 285) reports the *last* matching selection. So with `-tall` and the default types, a file matching several types gets a run-to-run varying `def` in its `Glob`. That shows up in `--debug` output. Example: `main.py` matches both `py` and `python` in the test fixture.
   - This is the real determinism fix. The body should name it, and the test should cover it: build with `select("all")`, match `main.py`, and assert on the reported def. The test should not check `definitions()` order, which was always sorted.
   - The body also calls the change "purely organizational — the matching behavior is identical." For the `all` case that isn't quite true.

*Contribution policy*

3. **The body doesn't meet `AI_POLICY.md` (repo root, also linked from `CONTRIBUTING.md`).**
   - The policy says: "proposed changes in your own words. This includes the pull request body" and "Pull requests that appear in violation of this will be closed, perhaps without notice."
   - The body asserts benefits it never shows: "improves determinism for build systems and CI pipelines," plus a reproducibility claim that the code contradicts (finding 1).
   - Taken together, that reads as generated text that nobody checked against the code. The author needs to rewrite it in their own words and say what actually changes.
   - Holds if: the maintainer reads the body as AI-generated without a human in the loop.

**Nit**

- `types.rs:584-587`: the test comment talks about "HashMap iteration quirks" in a module that no longer uses `HashMap`. If the test stays, it should describe what it guards.

Lean: -17 lines possible. `test_deterministic_order` can go: it passes on base and asserts the sort order that `definitions()` already guaranteed. A test of the `select("all")` case would replace it.

I would not merge this as it stands.
