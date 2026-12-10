Important: 2, Nit: 1, Pre-existing: 0

**Important**

*The PR's stated reason is false*

1. `crates/ignore/src/types.rs:367-375`, and the body's lines 3 and 5. The body says the switch "makes the output reproducible across runs" and "improves determinism for build systems and CI pipelines." But the output was already deterministic before this PR. At `base`, `TypesBuilder::definitions()` ended with `defs.sort_by(|def1, def2| def1.name().cmp(def2.name()))`, which is the line this diff deletes. Its doc comment, which the diff leaves alone, says "Definitions and globs are sorted." `Types::definitions()` (line 248-253) returns that same sorted vec, and that's what `rg --type-list` prints. So on base, `--type-list` and every `definitions()` caller already got the same order on every run. Swapping the HashMap for a BTreeMap and dropping the sort gives the same output. The only thing the PR really changes is the order `select("all")` and `negate("all")` push selections (lines 382 and 396). There every selection is the same kind (all Select or all Negate), so whether a path is whitelisted or ignored can't change. All that could change is which def `Glob` reports when you run with `--debug`, and the body doesn't mention that. "Eliminates redundant sorting operations" also isn't backed by any number: it removes one sort of a few hundred entries per build and makes every `types.get` in `build()` an O(log n) lookup. With no issue linked, no bug, and a false premise, this is churn the maintainer would close. If the real goal is a deterministic `-tall` debug report, the PR needs to say that and show the case.

2. `crates/ignore/src/types.rs:583-599` (`test_deterministic_order`). This test also passes at `base`, because base's `definitions()` sorted by name. So it doesn't fail when the change is reverted, and it guards nothing the PR introduces. Its comment says "regardless of HashMap iteration quirks", but no HashMap is left in the file. Following `references/lean.md` ("One good test per cause, the kind that fails when the bug comes back"), it should be dropped. If (1) turns into a real `-tall` fix, it should be replaced with a test of `select("all")` order.

**Policy (part of 1, so the checker sees it on its own)**

AI_POLICY.md:17 requires "proposed changes in your own words. This includes the pull request body". Line 21 says PRs that look like the work of autonomous agents "will be closed, perhaps without notice." The body is generic boilerplate ("purely organizational", "build systems and CI pipelines"). It makes a factual claim that one read of the deleted sort line shows to be wrong. And it gives no human reason for the change. Under that policy, a body like this on a no-issue refactor is a likely close in its own right.

**Nit**

- `crates/ignore/src/types.rs:593` `let _ = btypes.build().unwrap();`: the result is thrown away, and `definitions()` reads the builder rather than the built `Types`, so this line does nothing for the assertion.

Lean: -17 lines possible (the whole test). If finding 1 holds, the whole 22-line diff could go.

I wouldn't merge this as it stands.
