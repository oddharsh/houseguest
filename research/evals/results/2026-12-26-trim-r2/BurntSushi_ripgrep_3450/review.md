Important: 2, Nit: 1, Pre-existing: 0

I'd close this PR. The bug it says it fixes isn't in the base code, and its new test passes without the change.

## Important

**The PR fixes a bug that doesn't exist (and the body says so in its own diff)**

- `crates/ignore/src/types.rs:367-375` (`TypesBuilder::definitions`). The body says the change "makes the output reproducible across runs". The output was already reproducible. On `base`, `definitions()` ended with `defs.sort_by(|def1, def2| def1.name().cmp(def2.name()))`, which is the line this diff removes at old line 374. The doc comment above it still says "Definitions and globs are sorted." The only sorted output in this builder was already sorted by name. A `BTreeMap` keyed by `name` gives exactly that order, so `definitions()` returns the same value before and after the PR for every input.
- The only change a user can actually see is elsewhere, and the body doesn't mention it. `select("all")` and `negate("all")` (`types.rs:382` and `:396`) walk `self.types.keys()`. Their order now goes from random to sorted. `Types::matched` (`types.rs:285`) takes `matches.last()`, so for `--type all` on `main.py` the reported def (`py` or `python`) used to vary from run to run and is now always `python`. The whitelist/ignore result doesn't change, because every `all` selection has the same polarity. This is the one real effect of the PR, and the body denies there is one ("purely organizational — the matching behavior is identical"). No issue or user report is linked asking for it.
- What a maintainer is left with is churn in a published library crate (`ignore`): `HashMap` lookups become O(log n) `BTreeMap` lookups for about 300 default types, and the premise for doing it is wrong. To get this merged, the author would need to drop the "reproducible output" claim, explain the `all` ordering change and why it matters, and link a concrete case.

**The new test can't fail on the base code, and its comment describes code that no longer exists**

- `crates/ignore/src/types.rs:583-598` (`test_deterministic_order`). It checks that `definitions()` returns names in sorted order. `base` already guaranteed that with the explicit `sort_by`, so the test passes with or without the PR. It covers none of the changed behavior, which is the order of `select("all")` / `negate("all")`. The comment, "regardless of HashMap iteration quirks", refers to a `HashMap` the PR removes. `let _ = btypes.build().unwrap();` (line 592) does nothing that affects the assertion.
- AI policy (`AI_POLICY.md`, line 21): "This project requires a human in the loop who understands the work produced by AI. **Autonomous agents are not allowed**… Pull requests that appear in violation of this will be closed." Three things together match the pattern the maintainer closes on sight:
  - the body's false description of what the code does,
  - a test that checks the pre-existing invariant rather than the change,
  - stale wording about `HashMap` in the test comment.

  Line 17 also requires the PR body to be in the contributor's own words. Holds if: the author used an LLM to write the change or the body without a human reviewing it.

## Nit

- `pr-body.md`: "eliminates redundant sorting operations" counts one `O(n log n)` sort over about 300 entries, run in `build()`, as a benefit. That isn't measurable, and `def.globs.sort()` still runs per def. If the PR survives, the body should say the real reason for the change.

(I left out the formatting problems: the `assert_eq!` layout, the missing blank line before `#[test]`, and the trailing blank line before `}`. The `cargo fmt --all --check` step in `.github/workflows/ci.yml:229` will catch those.)

Lean: -4 lines possible. Drop `let _ = btypes.build().unwrap();` and the comment with the stale `HashMap` wording, or drop the whole test, since it duplicates what `test_invalid_defs` already relies on.
