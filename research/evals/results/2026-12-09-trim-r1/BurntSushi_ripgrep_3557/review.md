Important: 1, Nit: 0, Pre-existing: 0

The code is correct, as far as I can tell. The one blocker is the performance evidence. I'd ask for changes on that point alone.

**Important**

*Class: the body makes a performance claim it doesn't back up*

- `pr-body.md` line 5 (it covers the change at `crates/ignore/src/dir.rs:600`). Speed is the PR's only reason to exist, and the body gives numbers nobody can check:
  - "Warm incremental matching improves 13.4%" and "replay allocates or reallocates about half as often" don't match any benchmark in this repo. The body names no harness, command, corpus or sample count.
  - "Warm-cache walks of the Ruff and uv checkouts improve 1–4%" gives no command line (for example `rg --files` or `hyperfine`), no spread and no run count.
  - "the cached ignored-path control is 3.3% slower" is a regression the body states without explaining it.

  On the matching path, the diff only adds one bool check (`&& self.inner.has_absolute_parent_rules`) and stores one field per `IgnoreInner`. A 3.3% slowdown from that is very unlikely to be real. If it's noise, then noise is about 3%, and the 1–4% end-to-end gains are inside it. Only the 13.4% figure stands out, and it comes from a micro-benchmark nobody can rerun.

  A maintainer who keeps a high bar for perf PRs would want three things: the exact commands, before/after with spread on `rg` itself, and either an explanation of the 3.3% control or an admission that it's noise. Without them, the change is a new invariant to maintain (`has_absolute_parent_rules` has to stay accurate, it's inherited through `add_child_path_with_found_ignore_files` at `dir.rs:453`, and it's cached through `compiled`) with no shown benefit.

**What I checked and found sound**

- **Same result when the pass is skipped.** When `has_absolute_parent_rules` is false, every absolute parent's four matchers are empty (`Gitignore::is_empty` reads `set.is_empty()`, `gitignore.rs:171`), so the skipped loop could never have set any `m_*`. The loop's only other effect is updating `saw_git`, and nothing reads `saw_git` after the loop (`dir.rs:669-689`).
- **Repository boundaries still count.** `any_git` is still computed over all parents (`dir.rs:565-566`). That's what the "Repository boundaries still affect Git ignore rules" sentence means. The new test `absolute_parent_repository_without_rules` covers it and would fail if the check moved inside the skipped block.
- **Caching across walk roots.** Entries in `compiled` are keyed by absolute path, so a reused entry has the same ancestors and carries a correct `|=` flag.
- **Shadowed `path`.** Explicit and global matchers still use the outer `path`, as they did before.
- **Other callers.** `walk.rs:2046` only uses `is_absolute_parent()` and is unaffected.

I don't think the diff has anything to trim. The four-term check has no existing helper to reuse, and the two tests each cover a separate cause.

I wouldn't merge until the benchmark evidence is reproducible.
