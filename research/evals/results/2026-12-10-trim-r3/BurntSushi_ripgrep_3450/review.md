I've finished reading the diff and the code it touches, and I'm writing up the review now.

Important: 2, Nit: 1, Pre-existing: 0

**Important**

*The motivation is false: nothing here was nondeterministic*

1. `crates/ignore/src/types.rs:367-375` (`definitions()`): the body says the change "makes the output reproducible across runs" and helps "build systems and CI pipelines." But at `base`, `definitions()` already ended with `defs.sort_by(|def1, def2| def1.name().cmp(def2.name()))`, so its output was already in a fixed order. Its doc comment still says "Definitions and globs are sorted." `str::cmp` and the `Ord` that `BTreeMap<String, _>` uses are both byte order, so the order is exactly the same before and after.
   - The new `test_deterministic_order` (`types.rs:583-598`) passes unchanged on `base`, so it doesn't test anything this PR does.
   - The PR replaces an O(n log n) sort that runs once on about 300 entries, and pays for it with O(log n) lookups in `build()` (`types.rs:330`) and `add_def` (`types.rs:464,469`). That's churn in a published crate (`ignore`) with no issue behind it. A maintainer would close it rather than ask for changes.

2. The body describes the change wrong and appears to break the AI policy:
   - The only behavior that does change goes unmentioned. `select("all")` and `negate("all")` (`types.rs:380-403`) loop over `self.types.keys()`, so with `HashMap` the order of the "all" selections was random. `Types::matched` (`types.rs:284-288`) reports the *last* matching selection's def. So with `-tall`, which type ripgrep's `--debug` output names for a file like `x.py` (`py` or `python`) used to vary between runs, and now it doesn't. The Whitelist/Ignore result is the same either way, so "matching behavior is identical" is only half true. If this is the real reason for the PR, the body should say so and the test should cover it.
   - The body is generic, written as claims, and misstates what the code did. That fits what `AI_POLICY.md` forbids: "Autonomous agents are not allowed to be used for contributing to this project. Pull requests that appear in violation of this will be closed." It also breaks "proposed changes in your own words. This includes the pull request body." `CONTRIBUTING.md` adds: "Contributions not following the AI Policy will be closed."
   - Holds if: the contributor didn't write the body themselves or can't explain the change, which the repo alone can't settle.

**Nit**

- `types.rs:585-587`: the test comment says the test guards against "HashMap iteration quirks," but the map is no longer a `HashMap`, and `definitions()` never depended on hash order anyway. The `let _ = btypes.build().unwrap();` at `types.rs:592` does nothing for the assertion. (rustfmt would also re-wrap the `assert_eq!` and drop the trailing blank line; CI catches that, so I'm not counting it.)

Lean: -6 lines possible. Dropping the test entirely removes everything above, since it duplicates what `definitions()` already guaranteed.

I would not merge this.
