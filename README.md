# houseguest

A Claude Code plugin for contributing to repos you don't own. It reads the house rules first, matches how the place is kept, and proves the fix works before asking to merge.

```
/plugin marketplace add oddharsh/houseguest
/plugin install houseguest@houseguest
```

Needs `gh` (authenticated), `git`, and `jq`; Gerrit projects also need `curl`. To try it for one session from a clone: `claude --plugin-dir ./houseguest`.

## Why it exists

Maintainers close low-effort PRs for 3 reasons. houseguest runs a phase against each one.

| Why the PR gets closed | What catches it |
|---|---|
| It duplicates or contradicts a decision already made | Intent check and recon, before any code |
| The code looks foreign to the codebase | Style fingerprint, plus the repo's own linters on your diff |
| The description claims things nobody checked | Red-green proof, plus a final check on base and HEAD |

## How it works

1. **Intent check.** Decides whether the behavior is deliberate, without being told anyone thinks it's a bug.
2. **Recon.** AI policy, vouch lists and auto-close bots, text planted for AI agents, duplicates, rejected attempts, open PRs on your files, fixes already upstream, and regressions that show only on a beta or canary build, bisected to the commit that caused them. Ends in GO, DOCS, or stop.
3. **Style.** Fingerprints the repo's formatters, linters, and commit conventions.
4. **Write.** The smallest change that fully fixes it, one concern per PR.
5. **Proof.** The test fails without the fix, passes with it, covers every hunk, and survives 10 reruns.
6. **Copy.** PR text sized to the repo's pre-LLM baseline.
7. **Maintainer review.** A busy maintainer's read of the diff, for up to 3 rounds. A second agent checks each blocking finding against the code before it costs a round.
8. **Final check.** Reproduces each problem exactly as the report posed it, on base and HEAD.

Each phase runs in its own subagent, so the agent that wrote the fix never grades its own proof. Phases talk only through a ledger in `.git/houseguest/<branch>/`, which git never tracks.

`next.sh` reads the ledger and names the first phase that doesn't hold on HEAD, so a new commit or a rewritten PR body sends the job back to the phase that has to rerun. A session that starts on a branch with a ledger gets that line automatically. A hook blocks `gh pr create` until every phase holds, checking the same list, seals included. Gerrit projects (Chromium, Go, Android, Qt, Wikimedia) get the same gate on `git cl upload`, `git review`, `repo upload`, and pushes to `refs/for/`.

When you can merge the PR yourself, the hook also gates `gh pr merge`. Every review comment needs a verdict first: agreed, with the commit that fixed it, or disagreed, with evidence a script can check and a reply posted. The merge has to land as one commit so a maintainer can revert it in one click. Anything a revert can't undo, like a migration, needs another maintainer's approval, and auto-merge is blocked.

Nothing reaches upstream without your yes.

## Rooms

`room.sh` sorts the target repo into one of 3 rooms, and the job changes with it:

| Room | When | What changes |
|---|---|---|
| own | The owner is your gh login, or the rooms file says so | The gate stays out of the way, so no `HOUSEGUEST_SKIP=1`. Only a PRIVATE security report still blocks a push |
| agents | 75% or more of the last 30 merged PRs by others carry a coding agent's mark, with at least 5 sampled | Every phase still runs. House defaults beat the neighbors on performance, safety, and robustness, PR text follows houseguest's rules over the repo's agent-written baseline, and a small reversible fix doesn't wait for a maintainer's yes. houseguest offers a separate `AGENTS.md` PR with the house rules the repo keeps breaking |
| guest | Everything else | Everything, as written |

The rooms file at `~/.config/houseguest/rooms` takes an owner or `owner/name` per line, then the room, and beats detection. A repo's line beats its owner's:

```
your-org own
your-org/shared-with-clients guest
someone/agent-run-repo agents
```

## When upstream says no

Sometimes you're the edge case: the maintainers declined the change, chose the behavior on purpose, or stopped maintaining your release line. houseguest then offers a fork you own, as light as it can be: a patch your package manager applies, or the source vendored at one commit and trimmed to what your code calls.

The fork keeps its rules in `FORK.md`, each in plain words with an example and a counterexample that are also its tests, so the code can be regenerated and rechecked. It updates only for a named commit that fixes something you hit, after reading every commit the update brings. These are houseguest's rules for your fork; upstream, the house rules still win. A fork rule that pins behavior upstream already has but never tests can go back as a test-only PR, so the next person who depends on it hears before a release breaks it. [skills/oss-pr/references/forks.md](skills/oss-pr/references/forks.md)

## Building big to post small

A port, a differential harness, or a fuzzer is cheap to build now, and too big to send anyone. houseguest can run one as a harvest: you build it in a repo you own, oracle first, and each upstream bug it finds goes out as its own small PR with red-green proof. The build stays home. [skills/oss-pr/references/harvest.md](skills/oss-pr/references/harvest.md)

## What's in it

| Piece | Job |
|---|---|
| `skills/oss-pr` | The phases, and the references they read |
| `skills/pr-copy` | PR, issue, and review-reply text outside an oss-pr job, such as in your own repos, using oss-pr's `pr-copy.md` |
| `skills/followup` | What's waiting on you across your open contributions, and how past ones ended (`followup.sh`, `outcomes.sh`) |
| `skills/practice` | Your own judgment across jobs: what you caught, steered, and threw away, read from the ledgers (`practice.sh`), against the skills in `craft.md`. Its retro clusters a repo's recent fixes by root cause (`retro.sh`) |
| `skills/bumps` | What your dependencies shipped since you last read their notes: what reaches your repo, what it unlocks, why the maintainers did it, and switches to try (`bumps.sh`). Past briefs are in `research/bumps` |
| `agents/` | `intent-check`, `maintainer-review`, `finding-check`, `final-check`, plus `second-fix` and `compare` for an optional blind second opinion |
| `hooks/gate.sh` | The PR gate |
| `hooks/session.sh` | Prints the next phase when a session starts on a branch with a ledger |
| `hooks/meter.sh` | Logs each phase's tokens and time to `~/.local/state/houseguest/phases.jsonl` when its subagent stops |
| `tests/gate.sh` | Runs the gate, `next.sh`, and `housecheck.sh` on inputs that once passed when they shouldn't: `bash tests/gate.sh` |
| `tests/controls.sh` | Switches off each refusal in `next.sh` in turn and checks `tests/gate.sh` then fails, so no guard can be dropped while the tests stay green: `bash tests/controls.sh` |
| `tests/errors.sh` | Checks every refusal `next.sh` and the gate can print has a row in `references/errors.md`, so a new one can't ship without its cause and fix: `bash tests/errors.sh` |
| `tests/evalscore.sh` | Runs the reviewer eval's scorer on hand-written verdicts, including the split by each finding's basis: `bash tests/evalscore.sh` |
| `tests/verify.sh` | Runs the reviewer eval's verify stage with a stub `claude`, and checks a finding the reviewer tagged argued gets no finding check: `bash tests/verify.sh` |
| `tests/house.sh` | Runs `house.sh --machine` on repos with root, nested, and legacy eslint and tsc configs, checking it adds a tool only when its command would load a config: `bash tests/house.sh` |
| `tests/lookups.sh` | Runs `policy.sh`, `channels.sh`, and `house.sh` against stub `gh`, `curl`, and `npm` that fail on cue, checking a failed lookup reads unknown: `bash tests/lookups.sh` |
| `tests/meter.sh` | Runs the meter and `outcomes.sh` on transcripts shaped like Claude Code's: `bash tests/meter.sh` |
| `tests/pinning.sh` | Runs the flow for sending a fork rule upstream as a test: `prove.sh` passes on a planted commit that breaks the rule, fails on a plant that misses it or carries a second change, and `next.sh` routes each intent verdict: `bash tests/pinning.sh` |
| `tests/practice.sh` | Runs `practice.sh` on ledgers shaped like real ones: `bash tests/practice.sh` |
| `tests/regression.sh` | Runs recon's flow for a bug seen only on canary against a stub `gh` backed by a local repo: `channels.sh` lists the bad commit, `git bisect run` names it, and `next.sh` reads the recon line: `bash tests/regression.sh` |
| `tests/bumps.sh` | Runs `bumps.sh` against a stub `gh`, and checks this repo pins its CI tools where Dependabot can read them: `bash tests/bumps.sh` |
| `tests/retro.sh` | Runs `retro.sh` on a repo with commits on fixed dates: `bash tests/retro.sh` |
| `tests/arrival.sh` | Runs `arrival.sh` on small repos carrying real vouch workflows, auto-closers, AI tripwires, and Claude Code config, each beside a near miss that has to stay quiet: `bash tests/arrival.sh` |
| `skills/oss-pr/scripts/` | 22 helpers, listed below |

<details>
<summary>The 22 scripts, and the question each one answers</summary>

| Script | Question |
|---|---|
| `gather.sh` | What does recon need from upstream, in one pass? |
| `policy.sh` | What's the repo's AI policy, wherever it lives? |
| `arrival.sh` | Will a bot close or flag your PR or issue as it opens, does the repo have text meant for AI agents, and does it ship Claude Code config that runs commands? |
| `room.sh` | Is this your repo, one run on coding agents, or someone else's house? |
| `codex.sh` | Which written rule sets (`AGENTS.md`, `REVIEW.md`, style guides) govern this change? |
| `cites.sh` | Do the files, lines, and functions a report cites exist? |
| `channels.sh` | Could a beta, canary, or nightly build behave differently for this bug? |
| `preview.sh` | Will reviewers get a preview build of a fork PR? |
| `prdefaults.sh` | What has an existing PR already settled before you add to it? |
| `recheck.sh` | What changed upstream since recon? |
| `followup.sh` | Which of your open PRs and issues are waiting on you, a review bot, or a competing fix? |
| `outcomes.sh` | What did each job spend, and did its PR merge? |
| `practice.sh` | Across your jobs, what did you catch, steer, and throw away, and where are you drifting? With `--by-month`: what each phase caught, and what slipped past them, per month |
| `retro.sh` | Which bugs did this repo fix lately, so you can ask what design would have prevented them? |
| `merge.sh` | Is every review comment answered, and can a maintainer revert your merge in one step? |
| `house.sh` | What enforces style in this repo, and how? |
| `housecheck.sh` | Does your diff pass the house rules and look like PRs that got merged? |
| `title.sh` | Does your PR or issue title match the ones this repo accepts? |
| `checks.sh` | Which property tests, fuzzers, or proofs does the repo already run? |
| `prove.sh` | Does the test fail without the fix and pass with it? |
| `receipt.sh` | Were the ledger's verdicts edited by hand? |
| `next.sh` | Which phase runs next, and why? |

</details>

## Does it work

- **PR length.** Outside contributors' PR bodies in 12 well-run repos had a median of 30 words before LLMs and 95 since mid-2025. houseguest writes to the old baseline. [research/pre-llm-prs.md](research/pre-llm-prs.md)
- **Reviewer recall.** Replayed against 23 public PRs, the reviewer named the maintainer's reason on 12 of 12 rejected ones. [research/reviewer-evals.md](research/reviewer-evals.md)
- **Reviewer noise.** On 11 PRs merged clean, it raised a blocking finding on 5, down from 8 before the 2026-10-31 prompt change, and 4 of those 5 hold up on GitHub. The finding checks confirmed all 5 and refuted none, so the drop came from the prompt. `research/evals/run.sh` rescores every prompt change.
- **Design sources.** Astro's factory, StrongDM's holdout scenarios, loki-mode's receipts, and others. [research/software-factories.md](research/software-factories.md)
- **Rattle.** What a codebase that agents wrote, and a checker judges, shows about labeled verdicts, claims tagged by how they're known, and keeping a record of attacks. [research/rattle.md](research/rattle.md)
- **Writing sources.** Brooker, Goedecke, Evans, *Docs for Developers*, and others, with what transfers from blog advice to PR text and what doesn't. [research/developer-writing.md](research/developer-writing.md)
- **Performance PRs.** 161 PRs by one perf contributor across 24 repos: what merged (one function, one checkable argument, instruction counts), and what got withdrawn or closed (bundles, parallel parsers, skipped contributing rules). [research/ossperf.md](research/ossperf.md) A second study reads 4 large Node perf PRs against the 40-odd that came before them, and remeasures one. [research/nodeperf.md](research/nodeperf.md)

## Auto mode, the sandbox, and a repo's own config

Auto mode approves most commands without asking you, so the settings below put a few decisions back in your hands. They belong in your own `~/.claude/settings.json`, since a repo file would make a cloud session wait on a prompt nobody sees.

**The skip flag.** `HOUSEGUEST_SKIP=1` takes a command past the gate. On a branch with a ledger, it also writes what it skipped to `skipped.md`, and the PR's limits sentence has to name it. Under auto mode, only a sentence in the skill stops the agent from adding it on its own. Have Claude Code ask you every time:

```json
{ "permissions": { "ask": ["Bash(HOUSEGUEST_SKIP=1 *)", "Bash(* HOUSEGUEST_SKIP=1 *)"] } }
```

Bash rules match the whole command, env prefix included, and an ask rule beats an allow rule that matches the same command (checked on Claude Code 2.1.352, 2026-12-18). The second rule catches the flag after another assignment, which the gate also accepts.

**Posting upstream.** Tell auto mode's classifier that anything public on someone else's repo is your call:

```json
{ "autoMode": { "soft_deny": ["$defaults", "Opening a PR, issue, or comment on a repo I don't own needs an explicit request"] } }
```

Keep `"$defaults"`, or your list replaces the built-in rules. `claude auto-mode critique` flags rules it reads as ambiguous.

**The sandbox.** The proof phase runs the upstream repo's test suite 10 times, and a deny rule sees only `npm test`, not what its dependencies do. Turn on `/sandbox` for houseguest jobs, and allow `github.com`, `api.github.com`, your Gerrit host, and the package registries the repo's tests install from. The sandbox blocks SSH keys, so push over HTTPS.

**The repo's own config.** A repo can ship `.claude/settings.json` with hooks, plugins, env, or allow rules, or turn the sandbox off, plus an `.mcp.json` with servers. That loads when you start Claude Code inside the clone, or a cloud session on your fork. `arrival.sh` reports it as `agent-config=RUNS`, and recon quotes it to you before either happens.

**Cloud sessions.** A cloud session gets the plugins synced from claude.ai, not ones you installed with `/plugin`, so it runs with no gate. Install houseguest in the environment's setup script, which runs before Claude starts:

```
claude plugin marketplace add oddharsh/houseguest
claude plugin install houseguest@houseguest
```

Allow `github.com` and `api.github.com` in the environment's network. On 2026-12-18 a cloud session without the script let a push through on a report recon had marked PRIVATE, and with the script the gate blocked it. Naming the plugin in a repo's `.claude/settings.json` didn't install it in a headless run, so use the setup script.

## Disclosure

Every PR it drafts ends with one line: "AI-assisted. Recon, red-green check, and PR text by houseguest," trimmed to the phases that ran. It uses the repo's own disclosure form when one exists, and stops when a repo bans AI contributions.

## Precedence and credits

The repo's tooling beats its written rules, which beat nearby code, which beat houseguest's fallback defaults. Those fallbacks adapt [anti-slop](https://github.com/dmmulroy/anti-slop), [deslop](https://github.com/maharshi365/deslop), [pstack](https://github.com/cursor/plugins/tree/main/pstack) by Lauren Tan (MIT), and [ponytail](https://github.com/DietrichGebert/ponytail)'s laziness ladder by DietrichGebert (MIT), and apply only to lines your diff touches. The finding check and the reviewer's list of things that aren't findings adapt Anthropic's [code-review](https://github.com/anthropics/claude-plugins-official/tree/main/plugins/code-review) plugin (Apache-2.0). The fundamentals page summarizes MIT's [Missing Semester](https://missing.csail.mit.edu/) (CC BY-NC-SA) and the open course materials of MIT 6.102 and 6.5840, CMU 15-213 and 15-445, OSTEP, and Stanford CS 253, and links one classic text per language family (SICP, Effective ML, Armstrong's thesis, Learn Prolog Now!, Thinking Forth, and Cummings' SNUG 2000 paper). The rules for review bots and for yielding to a duplicate PR adapt DeepSeek's [dsh-superagent](https://github.com/deepseek-ai/dsh-superagent-prototype) prompts (MIT).

## License

MIT. See [LICENSE](LICENSE).
