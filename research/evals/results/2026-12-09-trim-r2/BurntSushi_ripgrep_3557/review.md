Important: 0, Nit: 2, Pre-existing: 0
No blocking issues

I checked whether the new skip changes any match result, and it doesn't:

- **The skip only drops work that never matches.** When `has_absolute_parent_rules` is false, the custom, `.ignore`, `.gitignore` and `info/exclude` matchers on every absolute parent are empty. `Gitignore::matched` returns `Match::None` straight away for an empty matcher (`gitignore.rs:207`). So skipping the rewrite-and-match block at `dir.rs:600` gives the same result as before.
- **Repository detection still sees the absolute parents.** `any_git` at `dir.rs:565-566` still walks every parent, so a repository marker above the root still turns on `.gitignore` matching. The body's claim about repository boundaries holds, and `absolute_parent_repository_without_rules` tests it.
- **Global and explicit ignores are unaffected.** Line 609 defines its own `path` inside the block and line 665 updates `saw_git` there. Neither is used after the block: the global and explicit matchers at lines 669-679 use the outer `path`, and `saw_git` is never read again.
- **The cache stays correct.** The cache at line 232 is keyed by the parent's path, and a cached entry always has the same ancestors. So the flag it carries is still right for later roots. `has_absolute_parent_rules |= …` takes the parent's value through `add_child_path` (line 453) before it ORs in its own matchers. That fits how `has_git` and the other fields are passed down.
- **Policy.** The body is short, in plain prose, and quotes no AI output. Nothing in it conflicts with `AI_POLICY.md` as far as the PR text shows.

**Nits**

1. **pr-body.md:5: the benchmarks can't be reproduced from the body.** "Warm incremental matching" and "replay allocates or reallocates" point to a harness that isn't named, with no commands. The same paragraph says the cached ignored-path control is 3.3% slower, while the Ruff/uv walks improve 1–4%. With a gap that size, a maintainer can't tell gain from noise without the commands. Naming the harness and the exact invocations, or adding an `rg`/hyperfine run on a public tree, would answer that question before anyone asks it.
2. **dir.rs:1436-1483: the tests are heavier than an optimization needs.** Both tests pass on `base`, so they guard against future regressions rather than test a bug. That's fine. But `absolute_parent_rules_through_empty_directories` loops over all four ignore sources. The case the patch actually introduces is a rule two directories above the root reaching through empty middle directories. One file kind, such as `.gitignore`, covers that, and `absolute_parent_matchers_are_cached_across_roots` already exercises absolute-parent `.gitignore` matching.

Lean: -20 lines possible (cut the four-name loop down to one ignore file).

I would merge.
