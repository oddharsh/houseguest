I'm done reviewing: I found nothing that would block the merge, and one minor nit about the PR body.

Important: 0, Nit: 1, Pre-existing: 0
No blocking issues

I read the full `matched_ignore` path and the builder in `crates/ignore/src/dir.rs`. The skip is sound:

- **The flag only skips work that couldn't change the result.** Every absolute-parent matcher is either built through `add_parents` (`dir.rs:241-250`, where the flag is set) or is the builder root (`dir.rs:844-865`), whose matchers are all `Gitignore::empty()`. When the flag is false, every absolute parent has an empty `GlobSet` (`gitignore.rs:171`), so it can never match.
- **Skipping the loop loses no Git state.** The only other thing the skipped loop does is update `saw_git` (`dir.rs:665`), and nothing reads it after the loop. `any_git` is computed beforehand over all parents (`dir.rs:565-566`), so a repository above the walk root without any rules still turns on `.gitignore` matching below it. The new test `absolute_parent_repository_without_rules` covers exactly that.
- **Explicit and global ignores are unaffected.** They sit outside the gated block (`dir.rs:669-682`).
- **The shared parent cache keeps the flag right.** A cached parent inner is keyed by its absolute path and holds `Arc`s to its whole ancestor chain. So its flag was computed from the same ancestors any later root would see. New parents built on top of a cached one carry its flag forward (`dir.rs:453`, `|=` at `:246`).
- **Children copy the flag but never set it.** `add_child_path_with_found_ignore_files` copies it (`dir.rs:453`), so rules found under the walk root don't wrongly turn on the absolute-path rewrite.

**Nit:**
- `pr-body.md:5` gives specific numbers ("warm incremental matching improves 13.4%", "replay allocates … about half as often", Ruff/uv walks 1–4%, a 3.3% slowdown on one control) but no commands or benchmark setup. Nothing in this repo is named "incremental matching" or "replay", so a maintainer can't rerun them. The likely first question is "how was this measured?". Adding the commands, or the `hyperfine` invocation and corpus, would answer it up front. Stating the 3.3% regression openly is good.

Policy: `AI_POLICY.md` asks for a human in the loop and a PR body in the contributor's own words. The body is short and specific, with nothing pasted from an AI and no instructions aimed at the reviewer. The diff gives me no reason to think it breaks the policy.

The change is small and correct, its two tests cover both directions of the new gate, and the lean pass found nothing to cut in the added lines. Would merge.
