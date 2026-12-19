# Refusals and what to do

`next.sh` and the PR gate (`hooks/gate.sh`) print these. Search this page for a few plain words of the message, up to its first name or path, since names and SHAs vary. Rows follow the phases, from intent to recheck; houseguest keeps no count yet of which ones come up most. `tests/errors.sh` fails when a refusal has no row here.

Two rules hold for every row:

- **Never edit a sealed file to pass.** `house.md`, `proof.md`, `final.md` and `recheck.md` are sealed by the script that wrote them. Rerun the script. A hand edit breaks the seal, and the gate refuses it.
- **Never use `HOUSEGUEST_SKIP=1` to get past a row.** Only the user may skip, and the skip is written to `skipped.md` for the PR's limits sentence.

## The ledger, phase by phase

| Seen | Cause | Do |
|---|---|---|
| `intent.md missing` | Phase 0 never ran on this branch. | Launch `agents/intent-check.md` in its own subagent, on a scratch clone. For a change that alters no existing behavior (docs, a new flag), write `VERDICT: N/A (<reason>)` yourself. |
| `intent.md has no filled-in VERDICT` | The file holds the template's `<...>` placeholder, or a list of choices. | Rerun the intent check. Don't pick a verdict yourself: the check is blind on purpose. |
| `recon.md missing` | Phase 1 never ran. | Follow `references/recon.md`, starting with `gather.sh`. |
| `recon.md has no DECISION` | recon.md exists but its decision line is missing or misspelled. | Write `DECISION: GO`, `STOP`, `ASK`, `DOCS`, `JOIN` or `PRIVATE`, exactly so: the gate reads it by machine. |
| `recon decided` (with STOP or ASK) | Recon ended the job, or wants a maintainer's answer before any code. | Report it to the user with links ("When recon says stop" in SKILL.md). Don't write code. |
| `recon decided DOCS, but intent.md doesn't say the behavior is INTENDED` | A docs-only PR claims the code is right, and only the intent check can back that. | Run the intent check. If it finds the behavior unintended, the fix is code: change the decision to GO. |
| `recon decided JOIN but pr-defaults.md is missing` | You're adding to someone's open PR without reading its defaults. | Run `prdefaults.sh` on that PR, then follow `references/existing-pr.md`. |
| `recon.md has no AI policy verdict` | The `- AI policy:` line is empty or a placeholder. | Run `policy.sh` (`gather.sh` runs it) and record its verdict. A policy that bans AI PRs is a STOP. |
| `recon.md doesn't say what happens to the PR on arrival` | The `- Arrival:` line is missing. | Run `arrival.sh` and record its `ARRIVAL` line. Anything it flags goes to the user before the PR opens. |
| `recon.md doesn't say where the bug reproduces` | `- Reproduces on:` is empty or says "not yet checked". | Run `channels.sh`, reproduce on prod and each build it marks DIFFERS, and record each result. For a change that isn't a bug fix, write `n/a: not a bug fix`. |
| `recon's reproduction is blocked by the setup` | A build failed to install or run, so the repro says nothing about the bug. | Fix the environment and reproduce. Don't record the bug as missing on that build. |
| `recon.md's Reproduces on line still has unfilled results` | A `<yes/no>` placeholder is left. | Reproduce on that build and write yes or no. |
| `the intent check found this behavior intended` | The maintainers chose this behavior, and recon named no factual error that choice rests on. | Make recon ASK the maintainers. Don't open a PR that undoes a decision. |
| `the intent check found conflicting sources on whether this behavior is intended` | The docs, code and history disagree about whether it's a bug. | Make recon ASK, quoting both sources. |
| `style.md missing` | Phase 2 never ran. | Follow `references/style.md`. If the user's skip file lists `style`, this phase doesn't run at all. |
| `house.md missing` | `housecheck.sh` hasn't checked the diff. | Run `housecheck.sh --base <branch>`. |
| `house.md was edited after housecheck.sh sealed it` | Someone changed the verdict by hand. | Rerun `housecheck.sh`. Answer a flag in `house-ack.md`, never in `house.md`. |
| `house rules check is` (FAIL or INCOMPLETE) | A linter or formatter the repo runs fails on your diff, or couldn't run. | Fix each FAIL, install what didn't run, and fix or acknowledge each flag in `house-ack.md`. Then rerun `housecheck.sh`. |
| `house.md is for` (another SHA) | You committed after `housecheck.sh` ran. It reads commit subjects, so a reworded commit counts. | Rerun `housecheck.sh` on HEAD. |
| `proof.md missing` | Phase 4 never ran. | Run `prove.sh` (`references/proof.md`). For a docs-only change, write `STATUS: N/A` with the SHA. |
| `proof.md was edited after prove.sh sealed it` | Someone changed the verdict by hand. | Rerun `prove.sh`. An uncovered hunk is answered in `coverage-ack.md`. |
| `proof status is` (FAIL) | Red-green, the flake runs, the suite or coverage failed. The STATUS line names which. | Read `proof.md`'s STATUS reasons and its Coverage list, fix the test or the fix, commit, rerun. |
| `the proof has failed on` (3 different trees) | Three rewrites since the last pass all failed. Another rewrite is unlikely to fix it. | Stop and ask the user, showing what failed each time. Write their answer to `proof-ack.md`. |
| `proof.md is for` (a tree that isn't HEAD's) | The code changed after the proof. A reworded message or squash keeps the proof; a code change doesn't. | Rerun `prove.sh` on HEAD. |
| `pr-title.txt or pr-body.md missing` | Phase 5 never ran. | Follow `references/pr-copy.md`. |
| `rounds.md has no STOP` | The maintainer review loop hasn't ended. | Run the review (phase 6) and a finding check per Important finding, until the loop stops, and write `STOP: clean`, `stand-still` or `budget` with how. |
| `the review loop stopped at` (stand-still or budget) | Findings are still open and the user hasn't ruled on them. | Show the user both sides of each, quoted. Write `decided` on the STOP line once they have. |
| `final.md missing` | Phase 7 never ran. | Launch `agents/final-check.md` in its own subagent, on a scratch clone, after review. |
| `final check is` (FAIL or BLOCKED) | The PR doesn't yet show it solves every problem it poses. | Read `final.md`, fix what failed, and rerun the final check. Each BLOCKED problem goes in the PR's limits sentence. |
| `final.md was edited after the final check sealed it` | Someone changed the verdict by hand. | Rerun the final check. |
| `final.md says the user checked it, but it isn't sealed as it stands` | The user ran the check on hardware the final check lacks, and the file wasn't sealed after writing it. | Write what they ran and saw, with `SHA:` and `BODY:` lines, then run `receipt.sh seal` on it. |
| `runs.log` (a broken chain) | The run log was edited, truncated or written by hand. | Rerun the final check, which runs each repro through `receipt.sh run`. |
| `runs.log shows nothing run on HEAD` | The final check ran on an older commit. | Rerun it on HEAD. |
| `runs.log shows nothing run on the base` | The final check showed the fix works but never showed the problem on the base first. | Rerun it: each problem on the base, then gone on HEAD. |
| `final.md doesn't say which pr-body.md it checked` | No `BODY:` line, so nothing ties the check to the text. | Rerun the final check. |
| `pr-body.md changed after the final check read it` | The body was rewritten, and the final check checks the body's claims. | Rerun the final check on the new body. Editing only YAML frontmatter above the body doesn't count. |
| `recheck.md missing` | `recheck.sh` hasn't looked upstream since recon. | Run `recheck.sh --save <ledger>/recheck.md` right before opening the PR. |
| `recheck.sh found changes upstream since recon` | Someone merged, opened or commented on something your PR touches. | Act on each item in `recheck.md`, then rerun it with `--since` set to its `Checked:` time. |
| `recheck.md was edited after recheck.sh sealed it` | Notes were written into the sealed file. | Rerun `recheck.sh --save`. Your own findings go in `recheck-notes.md`, which no seal covers. |
| `recheck.md is over an hour old` | "Right before the PR" means within the hour. | Rerun `recheck.sh --save`. |
| `lists` ... `which can't be skipped` | The user's skip file names a phase that can't be turned off, or a line with extra words. | Fix `~/.config/houseguest/skip`: one of the phases `next.sh` says it takes, one per line. |

## The gate

| Seen | Cause | Do |
|---|---|---|
| `houseguest blocked this` (PR or Gerrit change) | One or more rows above fail. The message lists each. | Work the list top to bottom with the oss-pr skill. If the user explicitly says to skip, first add each item to the limits sentence in `pr-body.md`. |
| `houseguest blocked this` (recon.md says PRIVATE) | Recon found a security vulnerability. Nothing about it may go public. | Report it through SECURITY.md's channel. A fix goes only to the advisory's private fork, whose name ends in `-ghsa-...`. |
| `houseguest stopped this` | `arrival.sh` found a bot that would close or flag the PR or issue, or text addressed to AI agents. | Show the user the report, quoted, and ask. With a ledger, write their answer to `arrival-ack.md` and rerun. |
| `title doesn't match the repo's title conventions` | The PR title uses something the repo's merged titles rarely do: another prefix pattern, more length than 9 in 10 of them, a comma or a semicolon. The flags name which. | Rewrite the title from `titles.json`'s examples, or explain in `title-ack.md` why it's right. |
| `title not checked` | `title.sh` hasn't learned this repo's titles. | Run `title.sh --save <ledger>/titles.json` (see `pr-copy.md`). |
| `houseguest blocked this issue` | An issue from a branch with a ledger gets the title check too. | See the two rows below. |
| `the title isn't checked` | `title.sh` hasn't learned the titles of issues the maintainers acted on. | Run `title.sh --issues --save <ledger>/issue-titles.json`. |
| `the title doesn't match the titles of issues this repo's maintainers acted on` | The issue title differs from the ones that got fixed. | Rewrite it, or explain in `title-ack.md` why it's right. |
| `houseguest blocked this merge` | You can merge this PR, and something is unanswered. | Answer each open comment ("When you merge it yourself" in the oss-pr skill), then rerun `merge.sh`. |
| `merge.sh says it isn't ready` | A review comment has no verdict, the merge isn't one commit, or a change no revert can undo lacks a second approval. | Do what `merge.sh` lists. A disagreement needs evidence a script can check and a posted reply. |
| `--auto merges whenever checks go green, so a comment that lands after this runs gets no answer before the merge. Run merge.sh, answer what it lists, and merge by hand` | Auto-merge can land the PR before a late comment is answered. | Run `merge.sh`, answer what it lists, and merge by hand. |
