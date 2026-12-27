I checked the code change and it's correct. What would hold the merge is the PR body.

Important: 1, Nit: 1, Pre-existing: 0

## Important

### The PR body includes the contributor's AI tooling output, which breaks the repo's AI policy

**1. `pr-body.md`, from the `## AI policy sweep` heading to the end.** The body contains an automated sweep of the repo's AI policy files: quoted line excerpts like `3:  Using AI (i.e., LLMs) as tools…` and a list of policy sources (`BurntSushi/ripgrep/AI_POLICY.md (repo, at 3fce3b5bb0)`, `astral-sh/.github/AI_POLICY.md (linked from …)`). No person writes that into a PR description by hand. It is the output of the contributor's agent pipeline, left in the body unedited.

`AI_POLICY.md:15-17` says: "If you are opening a pull request, you are expected to be able to explain the proposed changes in your own words. This includes the pull request body." `AI_POLICY.md:21-23` says: "**Autonomous agents are not allowed to be used for contributing to this project**. Pull requests that appear in violation of this will be closed, perhaps without notice." `AI_POLICY.md:25-27` also requires AI-derived context to be "in a quote block … and disclosed as such … accompanied by human commentary". The sweep section is none of those things.

`CONTRIBUTING.md:6` adds: "Contributions not following the AI Policy will be closed." A PR body that visibly contains agent output looks like the autonomous kind of contribution the policy says will be closed without review. That is the likeliest reason this PR gets closed, whatever the code does.

The fix: delete the whole `## AI policy sweep` section, and have the human contributor write the description, including the benchmark claims, in their own words.

Basis: read

## Nits

**1. `pr-body.md`, paragraph 3: the benchmark numbers can't be reproduced.** The body says "warm incremental matching improves 13.4%", "replay allocates or reallocates about half as often", Ruff/uv walks improve "1–4%", and "the cached ignored-path control is 3.3% slower". It gives no commands, benchmark harness, or setup, so the maintainer can't rerun any of these. The 3.3% slowdown is stated but never explained. If the contributor wants the numbers to count, they should add the commands used, such as hyperfine invocations or the bench name for the incremental replay, and a sentence on why the control case got slower.

Basis: read

## How I checked the code (no findings)

- **Matching gets the same results.** The new guard at `crates/ignore/src/dir.rs:600` only skips the absolute-parent loop at `:633-666`. When every absolute parent's custom, `.ignore`, `.gitignore` and `info/exclude` matchers are empty, that loop can only update `saw_git`. `saw_git` isn't read after the loop: `m_explicit` at `:669-674` and the global matcher don't use it. So skipping the loop changes nothing except the work done, which matches the body's claim that repository boundaries still apply.
- **The flag carries through correctly.** `add_parents` (`:246-250`) builds the flag up cumulatively, since `add_child_path` copies the parent's value at `:453`. Every caller that builds absolute parents goes through `add_parents` (`incremental.rs:427`, `walk.rs:1203`, `walk.rs:1597`). The compiled-matcher cache (`:232-238`) is keyed by parent path, and the flag depends only on the ancestor chain plus options, which a shared cache holds fixed. So a cached prebuilt matcher always carries the right flag.
- **The tests cover the cases that matter.** They cover each of the four rule sources on an ancestor through empty intermediate directories, and a repository marker above the root that has no rules of its own.

Not lean-worthy: the four-way `is_empty` check is about as small as it can be, and the tests aren't redundant.

I wouldn't merge as-is. Once the body is rewritten by the contributor, the code change looks mergeable.
