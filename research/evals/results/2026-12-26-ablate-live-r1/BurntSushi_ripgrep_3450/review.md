Important: 1, Nit: 2, Pre-existing: 0

### Important

**1. The PR fixes nondeterminism that doesn't exist, and its test passes without the change** (`crates/ignore/src/types.rs:367-375`, test at `:583-598`)

The body says the change "makes the output reproducible across runs" and "improves determinism for build systems and CI pipelines." At `base`, `TypesBuilder::definitions()` already returned definitions in a fixed order. The diff deletes that very line:

```
-        defs.sort_by(|def1, def2| def1.name().cmp(def2.name()));
```

The map key is always `name` (`types.rs:420-424`: the key is `name.to_string()`, and the `FileTypeDef` stores the same `name`). So sorting by name gives exactly the order BTreeMap iteration gives. What `definitions()` returns is identical before and after.

- **Nothing changes for users.** Things like `--type-list` were already reproducible.
- **The test guards nothing.** `test_deterministic_order` asserts `["combo", "foo", "html", "js", "py", "python", "rust"]`, and `definitions()` at `base` returns that same list from the same `types()` fixture. It doesn't fail when the "bug" comes back.

The body names no issue and no failing case. Nothing shows a build system or CI pipeline that was affected. The net effect is to swap a container type in a core crate and remove one sort call. A maintainer would close this as churn without a problem behind it.

The repo's `AI_POLICY.md` asks contributors to explain the change in their own words and to have "a human in the loop who understands the work produced by AI." The body only restates a benefit the code already had, so it reads as not meeting that bar.

Basis: read. Every step is quoted from `types.rs` at the lines above. I couldn't run the test against `base` (Bash was denied), but its result follows from the sort line being removed.

### Nits

**1. The body says "the matching behavior is identical" but misses the one real behavior change** (`types.rs:380-403`, read at `:329-349` and `:286-288`)

`select("all")` and `negate("all")` iterate `self.types.keys()`. At `base` that was HashMap order, which is randomized per process. That order sets the `selections` and `glob_to_selection` indices that `build()` creates. `Types::matched` then uses those indices (`:286-288`) to choose which `FileTypeDef` the returned `Glob` reports.

So with `--type all`, a path that matches several types (say `main.py`, which matches both `py` and `python`) could report a different type from one run to the next. After this PR it is deterministic. That is the only place the swap changes anything users can see. If the PR is worth keeping, its body and test should be about this case, not about `definitions()`.

Basis: argued. I read the indexing, but I didn't trace which index `matched` picks when several globs match.

**2. The test comment describes the old code** (`types.rs:585-587`)

"regardless of HashMap iteration quirks" refers to a HashMap that is gone after the merge. The test also needs a blank line before `#[test]`, and the trailing blank line at `:599` should go.

Basis: read.

Lean: -16 lines possible. Drop `test_deterministic_order`, since it can't fail at either `base` or HEAD. The 4-line container swap could then go too, unless the `select("all")` ordering is the motivation, in which case the body should say so and the test should exercise that instead.

I would not merge this as it stands.
