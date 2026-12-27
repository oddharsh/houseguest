I'd close this. The body says the PR fixes nondeterministic output, but the output was already sorted before this change. The swap does make one thing deterministic, the order of `--type all` selections, and the body never mentions it.

Important: 2, Nit: 2, Pre-existing: 0

### Important

**1. The body claims the PR fixes a problem that doesn't exist and skips the one thing the PR actually changes.**
- **The claim:** `pr-body.md:3` says the swap "makes the output reproducible across runs" and "eliminates redundant sorting".
- **Why it's wrong:** at `base`, `TypesBuilder::definitions()` already ended with `defs.sort_by(|def1, def2| def1.name().cmp(def2.name()))`. That's the line this diff deletes, at what is now `crates/ignore/src/types.rs:373`. Its doc comment at `:366` already said "Definitions and globs are sorted." So `definitions()` and `Types::definitions()` (`:251`) were already reproducible. The sort wasn't redundant; it was what made them reproducible. Swapping it for a `BTreeMap` gives the same order by a different route.
- **What the PR actually changes:** the order of `select("all")` / `negate("all")` at `types.rs:382` and `:396`. Both loop over `self.types.keys()`, so before this PR, `--type all` pushed selections in hash order.
  - That order matters. `Types::matched` (`:284-288`) reports the *last* matching selection's def as the matched `Glob`.
  - Concrete case: with defaults loaded, `select("all")` on `lib.rs` could report either `rust` or any other type whose globs include `*.rs`, depending on the run.
  - The body doesn't name this effect, and nothing tests it.
- **Fix:** if this is the point of the PR, the body needs to say so in plain terms. Otherwise the PR has no reason to exist.

**2. The PR body breaks the AI policy.**
- `AI_POLICY.md:15-16`: "If you are opening a pull request, you are expected to be able to explain the proposed changes in your own words. This includes the pull request body."
- `AI_POLICY.md:20-23`: "**Autonomous agents are not allowed to be used for contributing to this project**. Pull requests that appear in violation of this will be closed, perhaps without notice."
- `CONTRIBUTING.md:6` adds: "Contributions not following the AI Policy will be closed."
- Evidence that the body is machine-written:
  - It's generic boilerplate: "The change is purely organizational — the matching behavior is identical. It improves determinism for build systems and CI pipelines."
  - It names no build system or CI pipeline that ever saw nondeterminism, and per finding 1 none could have through `definitions()`.
  - The test comment at `types.rs:585-587` ("regardless of HashMap iteration quirks") describes a `HashMap` that the same diff removes.
  - Together with finding 1, the description and the code don't line up the way they would if someone had read the code being replaced.

### Nit

1. **The test doesn't check what changed.** In `test_deterministic_order` (`types.rs:583-598`):
   - `let _ = btypes.build().unwrap();` (`:592`) is dead. `definitions()` is read from the builder, not from the built `Types`.
   - The assertion checks `definitions()` order, which `base` already guaranteed. The test passes before and after the PR.
   - If the `select("all")` ordering is the real change, the useful test would assert on `Types::matched` after `select("all")`.
2. **The new test has formatting issues.** It has no blank line before `#[test]` at `:583`, and there's a trailing blank line before the closing `}` at `:599`. `cargo fmt --all --check` in `.github/workflows/ci.yml:229` covers formatting, so this will show up there anyway.

Lean: -16 lines possible. The new test is 16 lines and only re-checks the sorted order `base` already guaranteed. If the change stays, it comes down to the 3 lines that change `HashMap` to `BTreeMap` and the 1 deleted `sort_by`, plus a body that explains the `select("all")` effect.
