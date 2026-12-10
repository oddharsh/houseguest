Important: 2, Nit: 1, Pre-existing: 0

### Important

**1. The PR fixes no real problem, and the body's main claim is wrong**

- `crates/ignore/src/types.rs:367-375` (`TypesBuilder::definitions`) was already deterministic on `base`. The deleted line `defs.sort_by(|def1, def2| def1.name().cmp(def2.name()))` sorted the definitions by name every time. The same order now comes from `BTreeMap` iteration, so `definitions()` and `Types::definitions()` return exactly what they did before.
- The body says the change "makes the output reproducible across runs" and "improves determinism for build systems and CI pipelines." Neither is true for the output it means: `rg --type-list` was already reproducible. The body names no issue, no failing command and no CI symptom.
- The body also misses the one place where `HashMap` order did matter. `select("all")` and `negate("all")` at `types.rs:380-403` loop over `self.types.keys()` to push selections. `Types::matched` (`types.rs:284-293`) takes the last matching glob as the winner. So with `-tall`, a file like `main.py` that matches several types (`py` and `python` in the test fixture, and many overlapping default types) could report a different winning `FileTypeDef` from run to run. That is the only behaviour this PR actually changes, and the body neither names it nor tests it.
- Without a stated problem, this is churn: it swaps a data structure in a public crate's builder and shifts the default-types path from O(1) to O(log n) lookups, with nothing shown in return. ripgrep's `AI_POLICY.md` also applies: it requires "a human in the loop who understands the work produced by AI" and asks contributors to describe "proposed changes in your own words." A generic body whose central claim is false would read to this maintainer as unattended AI output, and the policy says such PRs "will be closed, perhaps without notice." To be mergeable, the body has to state the real effect (deterministic winner order under `select("all")`/`negate("all")`) and say why it matters.

**2. The new test passes on base too, so it guards nothing**

- `crates/ignore/src/types.rs:583-598` (`test_deterministic_order`) checks that `definitions()` returns names in sorted order. Base already sorted them explicitly, so the test passes with or without the change.
- If the `HashMap` came back, the test would still pass. The only regression it would catch is someone deleting the sort, which this PR has already done.
- Its comment ("regardless of HashMap iteration quirks") describes a problem `definitions()` never had.
- `let _ = btypes.build().unwrap();` does nothing for the assertion, since `btypes.definitions()` is called on the builder, not on the built `Types`.
- A test that matches the real change would build with `select("all")`, match a file covered by two types (e.g. `main.py` → `py`/`python`), and assert which def is reported. Alternatively, drop the test.

### Nits

- `crates/ignore/src/types.rs:364-366`: the doc comment still says "Definitions and globs are sorted." That's still true, but it now depends on the map type rather than an explicit sort. A short comment on the `types` field saying the `BTreeMap` order is relied on would stop someone switching it back to `HashMap` without noticing. Without it, the sort that was clearly intentional is now just a side effect of the container.

(I left out the test's layout — the `assert_eq!` wrapping and the blank lines around the `#[test]` — because the `cargo fmt --all --check` CI job will catch it.)

Lean: -16 lines possible. The test, as written, adds no coverage.

I would not merge this as drafted.
