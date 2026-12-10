Important: 3, Nit: 2, Pre-existing: 0

I'd close this. It describes a bug that isn't there and changes nothing a user would notice. The one real behavior change it makes isn't mentioned in the body.

## Important

**1. The body says the output wasn't reproducible, but base already sorted it** (`crates/ignore/src/types.rs:367-375`, `pr-body.md` lines 3-5)
- The PR deletes `defs.sort_by(|def1, def2| def1.name().cmp(def2.name()));` from `TypesBuilder::definitions()`. That line is proof the base output was already in name order on every run. The doc comment, still at line 366, says "Definitions and globs are sorted." `Types::definitions()` returns the same vector the builder made at line 323, so it was sorted too.
- So "makes the output reproducible across runs" and "improves determinism for build systems and CI pipelines" describe a problem that doesn't exist. No issue is linked and no case of non-reproducible output is given.
- What's left is swapping one map type for another to drop a single sort over a few hundred items. No measurement is given for that, and nobody asked for it.

**2. The body says matching is unchanged, but it misses the one behavior this does change** (`crates/ignore/src/types.rs:380-403`)
- `select("all")` and `negate("all")` loop over `self.types.keys()` and push one selection per key. Under `HashMap` that order was random. `Types::matched` (line 284-287) picks the selection from the last glob match, and `Glob::file_type_def()` (line 132, public API) reports that def.
- Concrete case: `rg -tall` (wired through `crates/core/flags/hiargs.rs:1198`) on `main.py`. With the test types, both `py` and `python` match. Under `HashMap`, which `FileTypeDef` gets reported could vary between runs. Under `BTreeMap` it's always the same.
- This is the only change in the PR a user could see. Yet the body says "the matching behavior is identical," and no test covers `select("all")` or `negate("all")`.
- Fix: either retitle the PR around this and add a test for `select("all")` that checks `file_type_def()`, or close it.

**3. The PR text and the test comment look machine-written, which breaks the project's AI policy**
- `AI_POLICY.md:15-16` (and the jiff policy that `CONTRIBUTING.md:5-8` links): "If you are opening a pull request, you are expected to be able to explain the proposed changes in your own words. This includes the pull request body."
- `AI_POLICY.md:21-23`: "**Autonomous agents are not allowed to be used for contributing to this project**. Pull requests that appear in violation of this will be closed, perhaps without notice."
- The tells:
  - `pr-body.md`: "The change is purely organizational — the matching behavior is identical. It improves determinism for build systems and CI pipelines." That's a generic justification, and per findings 1 and 2 it's wrong on both points.
  - `types.rs:585-587` (the new test comment): "regardless of HashMap iteration quirks." The same diff removes `HashMap` from this file, so the comment describes code that's gone. It reads like the tool's own reasoning pasted in, not something written about the result.

## Nit

**4. The new test passes on base too** (`types.rs:583-598`)
- Base sorted names in `definitions()`, so `["combo", "foo", "html", "js", "py", "python", "rust"]` already holds before this PR. The test shows nothing was fixed. It only guards the sort removal against a later switch back to `HashMap`, which the existing doc contract at line 366 already covers.
- `let _ = btypes.build().unwrap();` (line 592) has no effect on what's asserted, because `definitions()` reads `self.types` directly.

**5. Out-of-date comment in the test** (`types.rs:585-587`)
- The comment talks about `HashMap` quirks in a file that no longer uses `HashMap`. Drop it, or say what's actually being pinned: the name order of `definitions()`.

Lean: -17 lines possible. The test adds nothing over base behavior. Without it, the PR is a map swap with no measured reason, which means the whole PR doesn't need to exist.
