Important: 2, Nit: 1, Pre-existing: 0

### Important

**Purpose: the PR fixes a problem that doesn't exist, so the body's main claim is false**

1. `crates/ignore/src/types.rs:367-375` (`TypesBuilder::definitions`). The body says the change "makes the output reproducible across runs" and "improves determinism for build systems and CI pipelines". The output was already deterministic. The line this PR deletes is `defs.sort_by(|def1, def2| def1.name().cmp(def2.name()));` (the `-` hunk at old line 374). At base, `definitions()` already sorted by name. `Types::definitions` (`types.rs:248-253`) only returns that sorted `defs`, and its doc says "Definitions and globs are sorted."
   - **No user-visible change:** at base, sorting on `name()` gave the same order as iterating a `BTreeMap<String, _>` keyed by that same name, because `add` sets `key` and `name` to the same `name.to_string()` (`types.rs:420-424`). Users see no difference in `--type-list` or anything else.
   - **What actually changes:** the only orders the swap does change are `self.types.keys()` in `select("all")` and `negate("all")` (`types.rs:382`, `types.rs:396`). These decide which def a `-tall` match reports in `Glob` (`types.rs:285-288`). The body doesn't mention this, and the reported def isn't output that any build system consumes.
   - **The new test proves nothing:** `test_deterministic_order` (`types.rs:584-598`) passes on base too, since base sorted. It can't fail if the "bug" came back.
   - **Verdict:** there's no linked issue and no failing case, so this is churn in a crate the maintainer owns. I'd close it rather than merge it.
   - Basis: read

**Policy: the body looks like unreviewed AI output, and AI_POLICY says such PRs get closed**

2. `AI_POLICY.md:21` says: "**Autonomous agents are not allowed to be used for contributing to this project**. Pull requests that appear in violation of this will be closed, perhaps without notice." Line 17 also requires that the PR body describe the changes "in your own words".
   - The body (`pr-body.md`) makes a confident, false claim: it promises a determinism fix where the code was already sorted (see finding 1). Someone who understood the change would have caught that.
   - The test comment says "regardless of HashMap iteration quirks", which also misreads base. The test explains the fix with a quirk the base code didn't have.
   - That's the pattern the policy describes: no human in the loop who understood the work. `CONTRIBUTING.md:5-8` adds: "Contributions not following the AI Policy will be closed."
   - Basis: argued. The inferred step is how the PR was made. I can't see that from the repo; I'm inferring it from the false claim and the boilerplate wording ("purely organizational", "build systems and CI pipelines").

### Nits

- `crates/ignore/src/types.rs:585-587`: the comment says the test verifies order "regardless of HashMap iteration quirks". `definitions()` was never affected by those quirks, so the comment misleads future readers about why the code is shaped this way. Basis: read

Lean: -17 lines possible. Without a real behavior change, `test_deterministic_order` (`types.rs:583-598` plus the trailing blank line) duplicates what `test_invalid_defs` already relies on. More broadly, the whole PR could go.

I wouldn't merge this.
