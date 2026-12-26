I found no blocking issues, and I would merge it, though I'd ask for the benchmark commands first (the nit below).

Important: 0, Nit: 1, Pre-existing: 0
No blocking issues

**Is skipping the absolute-parent block safe?** Yes. Nothing else in `matched_ignore` depends on that block having run:

- **Path rewrite stays inside the block.** The rewritten `path` is shadowed inside the `if let` at `crates/ignore/src/dir.rs:601-667`. The explicit-ignore and global-gitignore matching after it (`dir.rs:669-682`) still use the original `path`, so skipping the block doesn't change their input.
- **Repository boundaries are unaffected.** `any_git` is computed over all parents before the gate, at `dir.rs:565-566`, so absolute parents that hold a `.git` with no rules still count as repositories. The only other state the block updates is `saw_git` (`dir.rs:665`), and nothing reads it after the block. The new test `absolute_parent_repository_without_rules` covers this case.
- **The flag covers all four matchers the block reads.** Those are custom ignore, `.ignore`, `.gitignore` and `info/exclude` (`dir.rs:637-664`), and the flag at `dir.rs:246-250` checks the same four. The global gitignore and explicit ignores sit outside the gate.
- **A rules file that is only `!allowed` still sets the flag.** `Gitignore::is_empty` is `self.set.is_empty()` (`crates/ignore/src/gitignore.rs:171-172`), and the glob set includes whitelist lines.
- **The flag passes correctly to children and cached parents.** `add_child_path_with_found_ignore_files` copies it from the parent (`dir.rs:453`). Within `add_parents`, `igtmp` inherits it before the `|=`. Prebuilt parents taken from the `compiled` cache (`dir.rs:232-238`) already carry the flag for their own ancestors, which are the same directories.
- **The other absolute-parent consumer doesn't use the flag.** `check_symlink_loop` (`crates/ignore/src/walk.rs:2046`) only looks at `is_absolute_parent`.

The first test, `absolute_parent_rules_through_empty_directories`, runs all four rule-file kinds through directories that have no rules of their own, including whitelist matches. That is the case a wrong flag would break.

**Nit**

- **The benchmarks can't be reproduced from the body.** `pr-body.md:5` cites "warm incremental matching improves 13.4%", allocation counts, Ruff/uv walk timings, and a 3.3% slowdown in the "cached ignored-path control". It gives no command, and "warm incremental matching" isn't a benchmark the repo has. This PR's only purpose is speed, and it admits a regression on one path, so the maintainer will want to rerun both numbers. Add the `hyperfine`/bench invocations and say what the control case measures. Basis: read.

The body is short and written in prose, and nothing in the diff or body conflicts with `AI_POLICY.md`. Whether a human was in the loop can't be judged from the repo.

I didn't run the tests or benchmarks; every point above comes from reading the code.
