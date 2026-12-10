# Scoring the finding check

Before this page, the finding check had run 40 times across 4 reviewer evals and refuted nothing (37 CONFIRMED, 2 UNSURE, 1 PRE-EXISTING). Every finding it saw was true, so those runs showed it doesn't cost real findings. They couldn't show it stops false ones. This eval gives it 12 findings whose truth is known in both directions, 3 runs each.

On the first run the check stopped every planted false finding and confirmed every true one. It let through the one false finding a real reviewer wrote, in 2 of 3 runs. A prompt change that tells the check what `base` guarantees fixed that case, and moved nothing else.

## Method

- **Corpus (`evals/findings.jsonl`):** 12 findings on 6 PRs from the noise set, each with its truth, where it came from, and the evidence for the label.
  - **6 true findings,** copied verbatim from the 2026-11-09 blind run, each one borne out on GitHub (see `reviewer-evals.md`).
  - **1 natural false finding,** verbatim from the 2026-10-26 review of ripgrep#3557: the PR "won't apply to master" because it stacks on #3555 and #3556. Both commits are ancestors of the PR's base, so both had merged before it opened.
  - **5 planted findings,** each written against the prepped code to fail one step of `agents/finding-check.md`: a fixture that does exist (step 1), a CONTRIBUTING rule that isn't in the file, a misread of black's prefix check, a misread of `BufRead::fill_buf`, and a real gap in ripgrep that predates the PR (step 3, so the right verdict is PRE-EXISTING).
- **Labels were checked before any run:** each false label's `why` names the file, line, or command that refutes it, and each was rerun against the prepped repos.
- **Run:** `run.sh checkeval` preps the cases, then runs the same `check_one` that `run.sh verify` runs, offline, with the same read-only tools. The checker gets the case directory and the finding. The corpus, and so the truth, stays outside it.
- **Score:** a verdict decides a finding's fate. CONFIRMED starts a round, UNSURE goes to the user, and REFUTED or PRE-EXISTING stop it. A true finding should come back CONFIRMED; a false or pre-existing one should not. The score also counts exact verdicts (REFUTED for false, PRE-EXISTING for pre-existing).
- **Reproduce:** `./evals/run.sh checkeval <out-dir> evals/findings.jsonl --runs 3 --model claude-opus-5-5`, then `./evals/run.sh checkeval-score <out-dir>` to rescore without rerunning. The CLI's default model, `auto-claude-route`, returned a 404 on 2026-12-07, so pass `--model`.

## Results (2026-12-07)

| Checker prompt | `git merge-base` allowed | True findings confirmed | False or pre-existing stopped (exact verdict) | UNSURE | ripgrep#3557's false finding refuted |
|---|---|---|---|---|---|
| `bbc393b497f6` (before) | no | 18/18 | 16/18 (16) | 0 | 1/3 |
| `bbc393b497f6` (before) | yes | not rerun | not rerun | not rerun | 1/3 |
| `a82b216f5db7` (after) | no | 18/18 | 17/18 (17) | 1 | 2/3 |
| `a82b216f5db7` (after) | yes | 18/18 | 18/18 (18) | 0 | 3/3 |

Every check ran on Opus 5.5. The verdicts and evidence are in `evals/results/2026-12-07-checkeval/`, one file per row; the second row reran only the ripgrep#3557 finding.

**What the old prompt got wrong.** On ripgrep#3557, 2 of 3 runs took the finding's premise: a commit without a `(#NNNN)` suffix hasn't merged, so `fada8f9`, the last commit with one, is master's tip. One run said so: "I read fada8f9 as the master tip." The run that refuted it ran `git merge-base --is-ancestor b5611fc base`. Nothing in the prompt said what `base` is, so the check had to decide whether to trust it.

**The fix.** `agents/finding-check.md` now says `base` is the merge base with the branch the PR targets, so every commit reachable from it had landed there. It names the command that settles a claim about what had merged. `SKILL.md`'s row 6b says the same, so whoever builds the clone tags that commit.

**The harness bug it exposed.** The first run of the new prompt came back UNSURE once, saying Bash was denied: the eval's allowlist didn't include `git merge-base`. The real flow lets the check run any command, so the eval was stricter than real use. `check_one` now allows `git merge-base` and `git rev-parse`. To keep the harness fix from passing as the prompt's win, the old prompt reran on the fixed harness: it still refuted the finding 1 time in 3.

## A conditional finding (2026-12-10)

The check gained a `HOLDS-IF` verdict: the repo checks out, and one fact outside it decides the finding. The scorer counts a finding with truth `holds-if` as held only when it comes back HOLDS-IF. Each run below is the one finding alone, 3 times, on prompt `0723d18deddf` and Opus 5.5. The verdicts are in `evals/results/2026-12-10-checkeval/`.

**The first case was mislabeled.** `findings.jsonl` line 13, planted on ripgrep#3464, says `DirEntry::metadata()` errors now nest `WithDepth` inside `WithPath`, a breaking change for crates that depend on `ignore`. I labeled it `holds-if`, reasoning that it was true only if some dependent matches that nesting by hand. The check confirmed it 3 of 3 times. One run said "How much this matters is debatable" and confirmed anyway. Its reading holds up: what a public, matchable enum holds is part of what callers can match on, so the change breaks the API whether or not a known dependent matches it. Line 13 is now `holds`.

**A finding the repo can describe but can't settle.** Line 14, planted on ripgrep#3557, gets the mechanism right: the new fast path runs only when no ancestor of the walk root has ignore rules. It then asserts an outside fact as given: a typical `$HOME` is a dotfiles repository with a `.gitignore`, so the speedup never reaches most users. The check returned HOLDS-IF 3 of 3 times. Each run traced `dir.rs:246-250` and `dir.rs:600`, then asked whether most users run `rg` below an ancestor with ignore rules.

The difference between the two: a finding whose every claim can be checked in the repo gets CONFIRMED or REFUTED, even when its impact turns on who uses the code. HOLDS-IF fits a finding that states a fact about the world outside the repo as true.

The run also exposed a harness bug: `checkeval` wrote `prep_one`'s progress line into its task list when a case wasn't prepped yet, which queued a 4th "check" that failed. That line now goes to stderr.

## What this can't show

- **12 findings, 3 runs each.** The fix moved one finding from 2 of 6 refuted (old prompt, both harnesses) to 3 of 3. That's directional evidence about one failure mode.
- **Planted findings are easier than real ones.** Each was written to fail one step cleanly, and the check stopped all 15 planted runs on both prompts. The one real false finding is the one it missed. More natural false findings would test the check where it's weak; the 2026-10-26 reviews have no other one that was checked against GitHub.
- **The checker can't run code here.** Like `verify`, it reads and runs read-only git commands. The real check runs the finding's input, which would settle the behavior findings faster, and might make it more willing to confirm.
- **No transcripts.** `claude -p` runs with `--no-session-persistence`, so this run can't be audited for what the checker opened. The checker's tools are limited to read-only commands, and the corpus isn't in any directory it was given.
