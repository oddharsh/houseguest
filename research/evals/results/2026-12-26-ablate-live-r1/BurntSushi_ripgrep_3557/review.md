Important: 0, Nit: 2, Pre-existing: 0
No blocking issues

I couldn't build or run the tests here because Bash was denied for `cargo test`. So everything below comes from reading the code, and I'm not saying "would merge" until the new tests have run green.

**Correctness, checked by reading the code.** When the new flag is false, skipping the absolute-parent block at `crates/ignore/src/dir.rs:600` doesn't change any match result:
- **The four matchers:** that block only consults `custom_ignore_matcher`, `ignore_matcher`, `git_ignore_matcher` and `git_exclude_matcher` on absolute parents (`dir.rs:637-664`). Those are exactly the four whose `is_empty()` feeds the flag (`dir.rs:246-250`). `Gitignore::is_empty` is `self.set.is_empty()` (`gitignore.rs:171-172`), so a whitelist-only file still sets the flag.
- **`saw_git`:** the block also updates `saw_git` (`dir.rs:665`), but nothing after the block reads it.
- **`any_git`:** this is still computed over all parents, including absolute ones (`dir.rs:565-566`). That's what makes the body's "repository boundaries still affect Git ignore rules" claim true, and `absolute_parent_repository_without_rules` covers it.
- **The shadowed absolute `path`:** it was always scoped inside the `if let`. The explicit and global matchers at `dir.rs:670-679` already used the caller's `path`, so they're unaffected.
- **Every `IgnoreInner` constructor sets the field:** `dir.rs:453` and `dir.rs:852`. A grep for `is_absolute_parent:` finds no third one.
- **Cached parents:** a cached parent reused through `compiled` (`dir.rs:232-239`) carries the flag it got when built from the same ancestor chain, so reuse across roots stays consistent.

**Nit: the benchmark numbers can't be reproduced as written.** `crates/ignore/benches/README.md` and `crates/ignore/benches/workloads.rs` define named benches:
- `incremental_warm` (`workloads.rs:257`)
- `incremental_ignored` (`workloads.rs:293`)
- `incremental_ignored_parent` (`workloads.rs:380`)
- `walk_*_serial` and `walk_*_parallel_*`

The body says "warm incremental matching", "replay", "Ruff and uv checkouts" and "the cached ignored-path control" instead. "Replay" doesn't match any bench name, so a reviewer can't tell which bench showed the 13.4%, or which control got 3.3% slower. The body also says it measured "against `3fce3b5`", but `git log 3fce3b5..base` lists commits that are in the PR's base and not in `3fce3b5`, including `c5e744c` and `b5611fc`. So the speedup may include gains from those commits rather than this one. Please name the bench functions, compare against the PR's actual base, and say whether the 3.3% slowdown is outside the noise. The new hot-path cost is one extra bool load, so a real 3.3% regression would be surprising.
Basis: argued. The bench names and the `3fce3b5..base` listing are read, but I couldn't confirm how `3fce3b5` relates to upstream master at the time the PR opened.

**Nit: the AI policy, which the maintainer will probably raise.** `AI_POLICY.md:17` requires the PR body and replies to be in the contributor's own words, and `AI_POLICY.md:21` says "Autonomous agents are not allowed… Pull requests that appear in violation of this will be closed." The body's compressed, metric-heavy style ("replay allocates or reallocates about half as often") is the kind of thing this maintainer asks about. Before submitting, the contributor should rewrite it in their own voice and be ready to explain the change themselves.
Basis: argued. Whether the body was written by AI can't be told from the repo.
Holds if: the body was produced mostly by an agent and not edited by the contributor.

**Lean:** nothing to cut. The flag is four `is_empty()` checks. There's one test per cause: rules through empty intermediate directories (looped over all four ignore-file kinds), and a repository marker with no rules of its own. Both mirror the neighboring `absolute_parent_*` tests.
