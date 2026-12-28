Important: 0, Nit: 1, Pre-existing: 0
No blocking issues

I would merge this. I read the change against `matched_ignore` and the parent-building code. I didn't run the tests or the benchmarks.

**Why skipping the parent block keeps results the same**

- **The flag checks the right matchers.** `crates/ignore/src/dir.rs:246-250` sets `has_absolute_parent_rules` from four matchers: custom, `.ignore`, `.gitignore` and `info/exclude`. Those are the only four the skipped loop reads (`dir.rs:637-664`).
- **An empty matcher never matches.** `Gitignore::matched` returns `Match::None` when `is_empty()` is true (`crates/ignore/src/gitignore.rs:207-209`). `is_empty()` is `self.set.is_empty()`, so a file holding only `!allowed` still counts as having rules.
- **Repository boundaries are still honoured.** `any_git` is still worked out over every parent, including the absolute ones (`dir.rs:565-566`). Inside the skipped block, `saw_git` only controls the next steps of that same loop. Nothing after the block uses it: `m_global` checks `any_git`, not `saw_git` (`dir.rs:675`). This backs the body's claim, and `absolute_parent_repository_without_rules` tests it.
- **The parent cache gives the same answer.** A cached entry is keyed by its parent path (`dir.rs:232`). Its flag comes from that path's own ancestors, so reusing it for a different root gives the same value.
- **Every place the struct is built sets the flag.** The builder root sets `false` (`dir.rs:852`) and children copy their parent's flag (`dir.rs:453`). Nothing else builds an `IgnoreInner`.
- **No written rule is broken.** `CONTRIBUTING.md` and `AI_POLICY.md` ask for nothing this diff misses. The body is short and written in the contributor's own words, and nothing in it suggests an autonomous agent.

### Nit

- **The benchmark numbers can't be reproduced from the body.** It reports "warm incremental matching improves 13.4%", a 1–4% gain on Ruff and uv walks, and "the cached ignored-path control is 3.3% slower". It gives no command, benchmark harness or run count to check them against. The PR exists for speed, and one case is a measured regression, so the maintainer will likely ask how to reproduce these and whether the 3.3% is above noise. One line with the commands, or the benchmark name, would answer that.
  Basis: read
