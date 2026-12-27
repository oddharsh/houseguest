Important: 2, Nit: 1, Pre-existing: 0

I'd close this. It fixes a problem that doesn't exist, and the body is a generated summary that describes the effect wrongly.

**Important**

1. **The body breaks the AI policy.** `AI_POLICY.md:15-17` says: "If you are opening a pull request, you are expected to be able to explain the proposed changes in your own words. This includes the pull request body…" And `AI_POLICY.md:20-23` says: "Autonomous agents are not allowed… Pull requests that appear in violation of this will be closed, perhaps without notice." `CONTRIBUTING.md` adds: "Contributions not following the AI Policy will be closed."
   - `pr-body.md` is three generic sentences: "The change is purely organizational", "It improves determinism for build systems and CI pipelines".
   - It names no issue, no command, and no output that was ever non-deterministic.
   - The test comment at `types.rs:585-587` says "regardless of HashMap iteration quirks", but no HashMap is left in the code.
   - Nothing in the PR shows a human understood the change. Finding 2 shows the main claim is wrong, which points the same way.

2. **The body claims a fix for nondeterminism that the base didn't have, and it gets the real behavior change wrong.**
   - **The claim isn't true.** On `base`, `TypesBuilder::definitions()` already ended with `defs.sort_by(|def1, def2| def1.name().cmp(def2.name()))`, the line this diff deletes. The function's doc comment (`types.rs:366`, "Definitions and globs are sorted.") already promised this. So `rg --type-list` and `Types::definitions()` were already reproducible. Swapping the sort for BTreeMap order gives the exact same output.
   - **The new test doesn't prove the claim.** `test_deterministic_order` (`types.rs:583-599`) passes on `base` unchanged, so it shows no fix.
   - **"Matching behavior is identical" isn't quite true either.** The one place the order really changes is `select("all")` / `negate("all")` (`types.rs:382`, `types.rs:396`), which walk `self.types.keys()`. `Types::matched` reports the last matching selection (`types.rs:284-288`).
     - Example: with `-tall`, `main.py` matches both `py` and `python`. Which definition goes into the returned `Glob` (and the "by type" debug logging) used to depend on HashMap order. Now it is always `python`.
     - Whitelist vs. ignore can't change, because every selection from "all" has the same polarity. But this is the only change a user could notice, and the body doesn't mention it.
   - **The cost claim is unmeasured.** "Eliminates redundant sorting operations" has no numbers. It trades one sort per `definitions()` call for O(log n) inserts on every `add()`, and `add_defaults` makes hundreds of those.
   - **What would fix it:** a body, in the contributor's own words, that names the `select("all")` effect and says why it matters. Without that, there's nothing to merge.

**Nit**

- `types.rs:583-600`: there's no blank line between `test_invalid_defs` and the new `#[test]`. There's also a stray blank line before the module's closing `}`. The rest of the module puts one blank line between tests. (I couldn't run tools for this review, so I didn't check whether `cargo fmt --all --check`, which CI runs at `ci.yml:229`, accepts the `assert_eq!(names, vec![…])` layout.)

Lean: -17 lines possible. The test adds nothing over the existing sort guarantee and passes on `base`. Without the test and the body's false claim, the rest of the diff is a container swap with no measured reason.
