Important: 3, Nit: 1, Pre-existing: 0

## Important

### False premise: the PR fixes ordering that was already fixed

**`crates/ignore/src/types.rs:371` (removed line `defs.sort_by(|def1, def2| def1.name().cmp(def2.name()))`)**

The body says the swap "makes the output reproducible across runs." On `base`, `TypesBuilder::definitions()` already sorted by name before returning, so `Types::definitions()` and anything built on it (`rg --type-list`) were already deterministic. The PR points to no output that changed between runs, and it links no issue or symptom.

The only order that really changes is the `"all"` expansion in `select` and `negate` (`types.rs:382` and `types.rs:396`). Those loops walked `HashMap` keys and now walk sorted keys. The body never mentions this, and it contradicts "purely organizational." Under `--type all`, the final selection still decides the match (`types.rs:284-293`), so matching results don't change. Which `FileTypeDef` the returned `Glob` reports can change, though.

If that is the motivation, the body should name it. As written, BurntSushi gets an unrequested refactor whose stated reason isn't true at the base, and he'd close it.

### Verification: the new test can't fail on base

**`crates/ignore/src/types.rs:583-599` (`test_deterministic_order`)**

The test asserts that `definitions()` returns names in sorted order. Base sorts them already (the removed line 371), so the test passes before and after the change and proves nothing about it. Three more problems:

- `let _ = btypes.build().unwrap();` throws the built `Types` away and isn't needed for the assertion.
- The comment says "regardless of HashMap iteration quirks," but the code no longer has a `HashMap`.
- The one behavior that did change, `select("all")` order, has no test.

A test that pins that change would build with `select("all")`, match a path two types share (`main.py` hits both `py` and `python`), and assert which def the `Glob` reports.

### AI policy: the body doesn't read as the contributor's own words

**`AI_POLICY.md:15-18`, enforced by `CONTRIBUTING.md:8`**

`AI_POLICY.md` says contributors "are expected to be able to explain the proposed changes in your own words. This includes the pull request body." `CONTRIBUTING.md` says: "Contributions not following the AI Policy will be closed." Lines 20-23 say PRs that appear to come from autonomous agents "will be closed, perhaps without notice."

The body has the usual generated-text tells: an em dash, "purely organizational," and "improves determinism for build systems and CI pipelines" with no build system or CI job named. Together with the false claim above, that is enough for this maintainer to close the PR under his written policy.

## Nit

- The title uses `fix(types):`, a conventional-commit prefix, and calls the change a fix when nothing was broken. I couldn't run `git log` offline to confirm the house title format, so I'm treating this as a hedge, not a hold.

Lean: -17 lines possible (the whole test; it pins behavior base already had)

I wouldn't merge this. The swap is harmless and does make `"all"` expansion deterministic. But the PR ships it with a wrong reason, a test that can't fail on base, and a body this maintainer's AI policy tells him to close.

### Lens: docs as the oracle for intent

The thing that decided this review is the line the PR deletes. `defs.sort_by(...)` at `types.rs:371` was the base code's written record that `definitions()` returns sorted output, and the doc comment at `types.rs:366` ("Definitions and globs are sorted.") repeats it. Before believing a claim that something is nondeterministic, check whether the code already pins the order. Here it did. The same shape shows up at `types.rs:250`, where `Types::definitions` makes the same promise.

### To check yourself

Background: a *red-green test* fails on the base commit and passes on the PR, for the reason the PR claims. If it passes on both, it is a regression guard at most, not proof of the change. The matcher keeps the *last* matching selection (`types.rs:284-285`).

Where to look: `select` at `types.rs:380-389`, plus the fixture in `types()` at `types.rs:528-539`, where `py` and `python` both match `*.py`.

What test would fail on `base` but pass on this PR's HEAD, and which assertion makes it fail on base?

Hint: on base, the order of the `HashMap` keys pushed by `select("all")` decides whether `py` or `python` is the last selection added.
