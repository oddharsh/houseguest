I'd request changes, but only on the description. The code change looks correct to me.

Important: 2, Nit: 1, Pre-existing: 0

## Important

**1. The speed numbers can't be reproduced, and the body admits a slowdown it never explains.**
This PR exists only to make things faster, so the numbers are the whole case. `pr-body.md:5` claims:
- "warm incremental matching improves 13.4%"
- "replay allocates or reallocates about half as often"
- "Warm-cache walks of the Ruff and uv checkouts improve 1–4%"
- "the cached ignored-path control is 3.3% slower"

What's missing:
- **No method.** There's no command, no `hyperfine` invocation, no base-vs-HEAD timings and no allocation counts. Nobody can rerun them.
- **Undefined terms.** "Incremental matching", "replay" and "cached ignored-path control" aren't anything in ripgrep or its benches. They read like names from a private test harness.
- **An unexplained slowdown.** The only new per-call work is one extra bool test at `crates/ignore/src/dir.rs:600`. The flag is written once per parent in `add_parents` (`dir.rs:246-250`) and copied once per child (`dir.rs:453`). Neither explains a 3.3% loss. Either it's noise, which would make 1–4% noise too, or something unmeasured is going on.

The fix: post the exact commands (for example `hyperfine 'rg --files <dir>'` at `base` and at HEAD) with raw numbers for each case. Explain the slowdown or drop it as noise. Drop the "replay" allocation claim unless it comes with the tool and its output.

**2. The body reads as pasted tool output, which the AI policy rules out.**
`AI_POLICY.md` line 17 says contributors must explain "proposed changes in your own words. This includes the pull request body". Line 21 says "Pull requests that appear in violation of this will be closed, perhaps without notice." `CONTRIBUTING.md` line 6 adds "Contributions not following the AI Policy will be closed."

`pr-body.md:5` is a run of harness labels ("replay", "cached ignored-path control", "warm incremental matching") with no human explanation of what was measured or why it matters. `pr-body.md:3` restates the diff. Nothing says why ancestors with no rules are common enough to be worth a new field on `IgnoreInner`.

The fix: rewrite the body yourself. Say what workload motivated this, how you measured it, and what the numbers mean.

## Nit

**`absolute_parent_repository_without_rules` (`dir.rs` test, diff lines 87–103) wouldn't catch a regression.**
- The only rule is `root/.gitignore`. `root` is added with `add_child`, so it's a non-absolute matcher and gets checked in the first loop (`dir.rs:568-599`). That loop never reads `has_absolute_parent_rules`.
- So the test passes on `base`. It also passes if line 600 is reverted, or if the flag is always `false`.
- The "repository boundaries still affect Git ignore rules" claim in `pr-body.md:3` is safe for a different reason: `any_git` at `dir.rs:565-566` walks every parent regardless of the flag. This test doesn't show that.

Either drop the test, or make it fail when the flag is wrong. One way: put the repository's `.git` above the root and its rule in a `.gitignore` between them, so the result depends on the absolute-parent loop running.

## What I checked and found correct

- **`saw_git`:** skipping the absolute-parent loop when the flag is false loses no state. `saw_git` isn't read after that loop. `m_explicit` and `m_global` at `dir.rs:669-682` match the original `path`, not the rewritten one, so they're unaffected.
- **Cached parents:** the flag is right for parents reused from `compiled`. Each cached `IgnoreInner` computed its flag from its own ancestors (`dir.rs:241` inherits it via `dir.rs:453`, then ORs in its own matchers).
- **The empty check:** `Gitignore::is_empty` (`gitignore.rs:171`) matches what the skipped loop could have matched. A rules file with only comments gives an empty set and matches nothing either way.
- **`absolute_parent_rules_through_empty_directories`:** this test does fail if either the inherit step (`dir.rs:453`) or the set step (`dir.rs:246`) is removed.

No lean findings. The added code is about as small as this optimization can be.
