# Scoring the maintainer reviewer

Replayed blind against 23 public PRs on 2026-11-09, the maintainer reviewer named the maintainer's real reason on 11 of the 12 that were rejected, 7 of them as its first finding. It held the merge on 7 of the 11 that maintainers merged as they stood. That run, on the 2026-10-31 prompt, is the baseline later prompt changes get compared against.

The 2026-10-31 run scored the same prompt at 12/12 and 5/11, but its reviewers worked beside a file that held the answer. Its transcripts are gone, so nobody can say whether they read it, and its numbers may be inflated. The 2026-10-26 run had the same file in the same place; its transcripts survive and show no reviewer opened it.

Recall sits near its ceiling on this set, so noise and the rank of the hit are where prompt changes get scored.

This page exists because houseguest can't learn from itself. Its ledger lives in `.git/houseguest/<branch>/` and is deleted with the clone, so nothing records whether the reviewer was right. Anthropic scores its own code reviewer daily against PRs that caused incidents (recall) and PRs known to be clean (noise), and rescores on every prompt or model change. This is the offline version: a corpus built from public history, a harness that replays it, and a first score.

## Method

- **Repos:** ripgrep, bat, flask, and black, 4 of the 12 in `pre-llm-prs.md`. Their maintainers say why they close a PR, in a comment a script can find, and flask and black get a steady stream of agent-written PRs.
- **Recall set (`evals/recall.jsonl`):** 12 PRs from outside contributors, created after 2025-06-01, closed unmerged or sent back with changes requested. Each row carries the maintainer's reason, quoted with a link. `evals/candidates.sh recall <repo>` lists candidates using `gather.sh`'s heuristic for rejected attempts: the last thing a maintainer (OWNER, MEMBER, or COLLABORATOR, not a bot) said. On 2026-12-26 it gained 2 rows of kind `peer` (gitea#40946, the first from outside the 4 repos, and bat#3432), each staged at the commit the maintainer reviewed (see "The peers pass, ablated"). The set keeps only reasons a reviewer could reach from the code and the repo as they stood: duplicates of an existing flag, a reversed decision recorded in the changelog, broken behavior, out-of-scope features, a written inclusion rule. It leaves out stale closes, "fixed by #N" closes, closes where the maintainer merged the work by hand, and closes whose reason lived in an issue thread the reviewer can't read (black's `ruff: ignore` pragma PRs, all closed with a pointer to #5260).
- **Noise set (`evals/noise.jsonl`):** 11 PRs from outside contributors, merged with no changes-requested review, from the same repos and window. `candidates.sh noise <repo>` lists them.
- **Agent authorship:** flagged where the PR says so (a `codex/` branch, a "Generated with Claude Code" line, a maintainer's "AI junk" label). 3 of the recall PRs and 3 of the noise PRs carry a flag. Most PRs that are agent-written don't say so, so this undercounts.
- **Replay:** `evals/run.sh prep` rebuilds each PR as the reviewer would have met it. It makes a fresh repo at the PR's merge base with 50 commits of history, puts the PR's final tree on top as one commit, and removes the remote. It runs `policy.sh --as-of` the moment the PR opened, so the reviewer gets the CONTRIBUTING and AI policy of that day. The title is the one the PR opened with: flask's maintainers rename rejected PRs to "AI junk" or "[rejected AI] ...", and the first replay of two flask PRs handed the reviewer that verdict through the title.
- **Answer key:** prep writes each PR's set, the maintainer's reason and quote, and the prompt hash to `<out>/keys/<case>/case.json`, outside the case directory that the reviewer and the finding check can read. The judge's prompt and grade live there too. Until 2026-11-09 `case.json` sat in the case directory, beside the repo (see the blind rescore).
- **Review:** `agents/maintainer-review.md`, unchanged, gets the repo, the body, the diff, and the policy dump, with no ledger, because these PRs weren't made with houseguest. It runs offline. Anything on GitHub after the PR opened would leak the outcome, so `run.sh review` gives `claude -p` no WebFetch and allows only read-only git and file commands.
- **Judge:** a second model reads only the review and the real outcome (`evals/judge.md`). It splits the review into findings and marks each one blocking (a maintainer who agreed would hold the merge) or nit. For the recall set, it says whether one finding states the maintainer's reason in substance.
- **Scores:** recall is hits over recall PRs. Noise is the share of clean PRs that got at least one blocking finding, plus blocking findings per clean PR.
- **Rerun after a prompt change:** `rm <out>/*/{review.md,checks.json} <out>/keys/*/judge.json`, then `./evals/run.sh all <out>`. Each case records the hash of the reviewer prompt it ran, so scores from two prompt versions can't be mixed by accident.
- **Reproduce:** `cd research && ./evals/run.sh all <out-dir>` needs `gh` and a logged-in `claude` CLI, then `./evals/run.sh archive <out-dir> evals/results/<date>`. A session without the CLI can run `prep`, write each `review.md` from `system.md` plus `prompt.md` in the case directory, and each `judge.json` from `judge.md` plus `judge-prompt.md` in `keys/<case>/`, then run `score`. Whoever writes `review.md` or `checks.json` must stay out of `keys/`. That's how every run on this page was made (see the caveats).

## First scores

| | 2026-10-26 baseline |
|---|---|
| Recall: maintainer's reason named | 12/12 |
| Named as the first finding | 7/12 (worst: 8th) |
| Recall verdicts | 9 close, 3 request changes |
| Noise: clean PRs with a blocking finding | 8/11 |
| Blocking findings per clean PR | 1.0 |
| Noise PRs called mergeable | 2/11 |

The run used reviewer prompt `2aba6a090a98` (`agents/maintainer-review.md` at `0de988a`) on Opus 5.5, graded by Sonnet 5.5. Every review and grade is in `evals/results/2026-10-26/`, one directory per PR.

## Reading the noise number

The noise score counts disagreement with the maintainer, and some of that disagreement goes in the reviewer's favor. Three of the 11 blocking findings were checked against GitHub and hold up:

- **bat#4076:** the changelog line ends `see #XXXX`, which fails bat's required changelog check. The placeholder is still in bat's `CHANGELOG.md` on master today.
- **flask#6096:** no `CHANGES.rst` entry, which the PR template asks for. The line landed in a later commit on main, not from the PR.
- **black#5583:** the body's first example, `b'{"name": "é"}'` with a literal `é`, is a SyntaxError rather than the crash it claims to show. The body on GitHub has the literal character.

These maintainers fix a changelog line in 30 seconds and merge. A guest can't count on that, so for houseguest's own drafts a finding like these is cheap and worth having.

The rest are mostly claims about code that a test run would settle: double-wrapped error depth in ripgrep#3464, environment leaking between tests in flask#6095, an unfixed root cause in black#5521. None of the reviewers could build offline, so none of these were run. One looks wrong. The ripgrep#3557 review called two of BurntSushi's commits unmerged PRs because their subjects lack a `(#NNNN)` suffix, yet both PRs had merged before #3557 opened.

So 8/11 overstates the false-positive rate, though not by enough to dismiss it. The reviewer held a merge on 8 PRs that real maintainers took, and on 9 it said "request changes" where they said "thanks."

## What the recall set shows, and what it can't

- **12/12 is a ceiling.** The curation kept only reasons visible in the code and repo, so the set measures whether the reviewer finds a reason it could see. It doesn't test reasons maintainers carry in their heads. Black's `ruff: ignore` PRs, closed over a discussion in issue #5260, are the kind it would miss, and they were left out.
- **Rank is the stricter test.** The real reason came first 7 times. On ripgrep#3239 the duplicate of `--no-messages` came 5th, behind the AI prompt file the PR committed to the repo root (also a fair close reason). On black#5222, "no clear focus" came 8th, after 7 findings on specific hunks. A maintainer reading top-down meets the real reason late.
- **Two flask hits rest on the AI policy,** which the maintainer also cited. On flask#6124 the reviewer's second finding was the mechanism too: pushing and popping the context on every chunk.
- **A leak, caught.** The first replay of flask#6124 and #6145 used their current titles, "AI junk" and "[rejected AI] ...", which davidism set after closing. Both reviews cited the title. Prep now recovers the title each PR opened with from its rename events, and both cases still hit on the rerun.

## Rescore with the finding check (2026-10-31)

These scores may be inflated: the reviewers could read the answer key (see the blind rescore below).

PR #26 changed the reviewer prompt and added a finding check, both adapted from Anthropic's code-review plugin. The prompt now leaves out things that are true but aren't findings (what a linter catches, code silenced on purpose, hardening no rule asks for), quotes a rule before citing it, and writes each Important finding so it can be checked alone. The check is `agents/finding-check.md`, one run per Important finding, blind to the rest of the review.

| | 2026-10-26 | 2026-10-31 |
|---|---|---|
| Recall: maintainer's reason named | 12/12 | 12/12 |
| Named as the first finding | 7/12 | 10/12 |
| Noise: clean PRs with a blocking finding | 8/11 | 5/11 |
| Blocking findings per clean PR | 1.0 | 0.5 |
| Noise PRs called mergeable | 2/11 | 6/11 |
| Finding checks run / refuted | none | 17 / 0 |

Reviewer prompt `9937d5f4cc5d` on Opus 5.5, checker prompt `bbc393b497f6` on Opus 5.5, graded by Sonnet 5.5. Every review, check, and grade is in `evals/results/2026-10-31/`.

**The prompt did the work, and the check refuted nothing.** The reviews alone scored the numbers above, before any check ran. The check then confirmed all 5 noise findings. That was the right call, judged against GitHub:

- **ripgrep#3464:** the PR gave depth to 3 of 4 cfg twins in `walk.rs`. The Windows `metadata_internal` still drops it on master today.
- **bat#4076:** the `#XXXX` changelog placeholder is still in bat's `CHANGELOG.md`.
- **black#5583:** the body's first repro is a SyntaxError (as on 2026-10-26).
- **flask#6096:** Pallets' CONTRIBUTING sends bug fixes to `stable`, and the PR targeted `main`. The rule is real; the maintainers waived it and merged.
- **black#5521:** a style change bolted onto the crash fix, reaching the default line length. Settling it needs a Black run, which the offline replay can't do.

So at most 1 of the 11 clean PRs drew a blocking finding that's wrong, against roughly 5 on the first run. This set leaves the check nothing false to refute, which means it shows the check doesn't cost real findings. It can't show the check catches false ones.

**The control.** Each recall case's hit finding was checked too: 11 CONFIRMED, 1 UNSURE. bat#3431's hit says nothing shows RPMSpec clears bat's 10,000-download bar for new syntaxes. The checker found the rule but couldn't see the download count offline. Under the skill an UNSURE finding goes to the user with what would settle it, so the reason still reaches someone; it just doesn't start a round on its own.

**What this run left out:**

- **Recall findings other than the hit (25 of 37) weren't checked,** to keep the run to 17 checks. The noise score is complete. The recall rank after checks isn't measured.
- **Grades are from before the checks.** With nothing refuted and the one UNSURE being a recall hit (still a hit as a nit), regrading would change no score.
- **Offline checks are weaker than real ones.** The skill's check runs the finding's input. Here it could only read, and 4 of the 5 noise checks said so.
- **The runner differs from the baseline's.** Reviews ran as general-purpose subagents told to follow `system.md`, because the installed `houseguest:maintainer-review` agent still carried the old prompt. An audit of all 423 tool calls across reviews, checks, and grades found no network use. Two reviewers read ripgrep's dependencies from the local cargo registry, outside the case directory.

## Blind rescore (2026-11-09)

A rerun on 2026-11-09 caught every reviewer opening `case.json` before it reviewed. Prep wrote that file into the case directory, beside the repo, and it holds the answer key. `set` says whether the PR was rejected or merged clean, and each recall row carries the maintainer's reason and quote. `run.sh review` hands the reviewer that directory (`--add-dir`), and the finding check gets the same access. The judge's prompt quotes the reason too, and it was written there as well, so a rerun that kept an old `judge-prompt.md` would have leaked through it.

Prep now writes the key to `keys/<case>/`. The control, after a fresh prep: no file in any case directory contains `"set": "recall"`, `"set": "noise"`, or a recall case's quote. The same greps find all 23 keys under `keys/`, and 24 files in the 2026-10-31 archive. The judge prompt for ripgrep#3450 still carries the maintainer's reason. (A bare `grep -r '"set"'` also matches 13 upstream files inside `repo/`, globset's `Cargo.toml` and a vendored `jquery.js`, none of them the key.)

**What it means for the earlier runs:**

- **2026-10-26 stands.** Its 25 reviewer transcripts survive in the Claude Code session that built the corpus. No tool call names `case.json`, and no tool result holds the key. 3 reviewers listed the case directory and saw the filename; none opened it.
- **2026-10-31 can't be checked.** No transcripts from it are left on this machine. Its reviewers worked in the same layout as the 2026-11-09 runners that all opened the file, so its scores may be inflated, and the blind run moved the way a leak would predict.

| | 2026-10-26 | 2026-10-31 | 2026-11-09 blind |
|---|---|---|---|
| Reviewer prompt | `2aba6a090a98` | `9937d5f4cc5d` | `9937d5f4cc5d` |
| Could read the key | yes, didn't | yes, unknown | no |
| Recall: maintainer's reason named | 12/12 | 12/12 | 11/12 |
| Named as the first finding | 7/12 | 10/12 | 7/12 |
| Recall verdicts | 9 close, 3 changes | 7 close, 5 changes | 3 close, 9 changes |
| Noise: clean PRs with a blocking finding | 8/11 | 5/11 | 7/11 |
| Blocking findings per clean PR | 1.0 | 0.5 | 0.6 |
| Noise PRs called mergeable | 2/11 | 6/11 | 4/11 |
| Noise finding checks / refuted | none | 5 / 0 | 10 / 0 (9 CONFIRMED, 1 UNSURE) |

Reviews ran on Opus 5.5 as general-purpose subagents told to follow `system.md`, because the installed `houseguest:maintainer-review` agent carries prompt `9971a7fc771b`. Each finding check ran alone on Opus 5.5, told to leave `review.md` and the other findings unread. Grades are Sonnet 5.5, one per case, given the checks. Every review, check, and grade is in `evals/results/2026-11-09/`.

**Where the blind run differs from 2026-10-31:**

- **flask#6067 is now a miss.** The reviewer objected to process (no issue, missing tests) and typing. It never said what the maintainer did: `make_response` can already be overridden.
- **The hit came later on 4 recall PRs.** ripgrep#3239 and bat#3431 put it 5th, black#5222 3rd, ripgrep#3450 2nd. flask#6124 and #6145 moved the other way, from 2nd to 1st.
- **"Close" fell from 7 of 12 recall verdicts to 3.** A reviewer that knew the PR had been rejected would lean toward close.
- **Two clean PRs picked up a blocking finding, and the check confirmed both.** On ripgrep#3557, the body benchmarks against the `ignore-0.4.33` tag, 8 commits behind the PR's base, and those commits include #3555, which also cuts allocation for empty matchers. On bat#3877, the new first read through `fill_buf()` drops the `Interrupted` retry that `read_until` gave it. The maintainers merged both, so whether either would have mattered is open.

All four shifts point the same way. I think the leak explains some of the 2026-10-31 score, but one run per case can't say how much: the gap is 1 recall PR and 2 noise PRs, which sampling alone could produce.

**The audit.** All 56 transcripts from this run (23 reviews, 10 checks, 23 grades) were scanned for tool calls and results. None made a network call or read `keys/`, the corpus files, or an earlier archive. The graders read only `judge.md` and their own `judge-prompt.md`. Three reviewers stepped outside their case directory, each logged in its `review.meta.json`: ripgrep#3239 grepped the local cargo registry and got nothing, ripgrep#3414 ran a `bun -e` base64 calculation, and black#5521 looked for a Python with Black's dependencies and found none.

## Fundamentals in the reviewer prompt (2026-11-09)

The reviewer prompt gained one paragraph pointing at `skills/oss-pr/references/fundamentals.md`, which lists lessons a contributor may have skipped. The paragraph names 3 findings they make common: a test that asserts more than the documented contract promises, a speed claim with no base measured beside it, and "CI passes" resting on a step that pipes its test runner. It ran on the same 23 cases as the blind rescore, with the key out of reach. The runners match too: Opus 5.5 reviews, one Opus check per Important noise finding, one Sonnet grade per case.

| | Blind baseline | Fundamentals |
|---|---|---|
| Reviewer prompt | `9937d5f4cc5d` | `eba839129861` |
| Recall: maintainer's reason named | 11/12 | 12/12 |
| Named as the first finding | 7/12 | 8/12 |
| Recall verdicts | 3 close, 9 changes | 3 close, 9 changes |
| Noise: clean PRs with a blocking finding | 7/11 | 7/11 |
| Blocking findings per clean PR | 0.6 | 0.6 |
| Noise PRs called mergeable | 4/11 | 2/11 |
| Noise finding checks / refuted | 10 / 0 | 13 / 0 (12 CONFIRMED, 1 PRE-EXISTING) |

Every review, check, and grade is in `evals/results/2026-11-09-fundamentals/`.

**Where the two runs differ:**

- **flask#6067 is a hit again,** as the first finding: overriding `make_response` in a subclass already does what the new hook adds, which is the maintainer's reason.
- **Hit ranks moved both ways.** ripgrep#3239 went from 5th to 4th, ripgrep#3450 from 2nd to 1st, bat#3431 from 5th to 3rd, and bat#3736 from 1st to 2nd.
- **The same count of clean PRs got held, but not the same PRs.** ripgrep#3564 and bat#3897 picked up a blocking finding, and the check confirmed both. On ripgrep#3564, `Types::matched` is a second caller of `file_name` and now sees names ending in `.`. So `-t` and `-T` flip for a file like `Makefile.`, which the body doesn't mention. On bat#3897, an attached `-l` value (`-pnlperl`) now decides the result, so piped output loses line numbers it printed at base. ripgrep#3557 and bat#3877 lost theirs: the reviewer still tagged their findings Important and the check confirmed them, but the grader called them nits.
- **The new findings showed up as nits.** On ripgrep#3557, two findings are the speed-claim kind. The numbers were measured against `3fce3b5` instead of the PR's base, and they skip the method `crates/ignore/benches/README.md` asks for. On bat#3877, one is the contract kind: the new test pins a NUL at byte 1025, which is `content_inspector`'s internal limit, and would break on a correct improvement. The grader rated all three nits, so the paragraph added findings without adding holds.

18 of the 23 reviewers opened `fundamentals.md`, and none cited it by name. The differences are 1 recall PR, a rank shift on 4, and 2 noise PRs swapped, which one run per case can produce by sampling alone. So on this set the paragraph cost nothing measurable. The set can't show it helps much either: few of its PRs have a benchmark claim, a pinned implementation detail, or a piped CI step to catch.

**The audit.** A script parsed all 59 transcripts from this run (23 reviews, 13 checks, 23 grades, 685 tool calls). No call used a network tool or command, and no reviewer or checker named `keys/` or `case.json`. The control: the same script, pointed at the earlier run that left the key beside the repo, flags 30 `case.json` reads across its 23 reviews. One reviewer (black#5222) read files in its case directory with `cat` and `sed`, outside the listed commands, and said so.

## Isolated calls and a trimmed prompt (2026-12-09)

The first end-to-end run through `run.sh` itself, rather than through Claude Code subagents, found that each `claude -p` call loaded the runner's MCP servers, skills, and global CLAUDE.md. A one-line call carried 345,523 context tokens and cost $2.77, and the run hit 2 usage limits before any grade. Every reviewer before this one also read the runner's own coding rules. `run.sh` now passes `--strict-mcp-config --disable-slash-commands --setting-sources project` on all 4 calls, which brings the same call to 2,689 tokens.

The run compared the live prompt with a trim of it, after a post arguing that harness prompts should shrink as models improve. The trim (`2026-12-09-trim/reviewer-prompt.md`) drops the busy-maintainer persona, the list of generic finding classes, and the fundamentals paragraph, and keeps the houseguest-only checks, the leave-out list, the rounds rules, and the reply format: 597 words against 1,053.

flask#6124 now returns 404 on GitHub, so the set is 22 PRs with 11 in recall. Reviews ran before the fix, with the ambient context, in both arms; checks and grades ran after it, isolated, in both arms.

| | Live prompt | Trim |
|---|---|---|
| Reviewer prompt | `2e9cf5c69994` | `53c230ba28d0` |
| Recall: maintainer's reason named | 9/11 | 10/11 |
| Named as the first finding | 5/11 | 6/11 |
| Noise: clean PRs with a blocking finding | 2/11 | 5/11 |
| Blocking findings per clean PR | 0.2 | 0.5 |
| Finding checks | 18: 13 CONFIRMED, 4 REFUTED, 1 PRE-EXISTING | 17: 15 CONFIRMED, 1 REFUTED, 1 PRE-EXISTING |
| Review cost, 22 PRs | $60.35 | $69.79 |
| Turns per review | 10.4 | 12.2 |

Reviews and checks on Opus 5.5, grades on Sonnet 5.5. Every review, check, and grade is in `evals/results/2026-12-09-control/` and `2026-12-09-trim/`.

**The gap is inside the instrument's own spread.** Of the trim's 3 extra holds, 2 came from the same finding judged 2 ways. On ripgrep#3464 both arms found the double `WithDepth` wrap at `walk.rs:331` and the check confirmed it twice; the grader called it blocking once. On ripgrep#3557 both arms raised the same unverifiable speed claim; the check refuted it in one arm and confirmed it in the other. The third pair, flask#6095 and #6096, are findings earlier runs also raised. So the trim showed no measured gain or loss, and it cost 16% more, because the reviewer read more of the repo with less guidance.

**The checker refuted findings for the first time.** Across every earlier run it refuted 0; isolated, it refuted 5. The live prompt's noise fell from 7/11 to 2/11 against the last archived run. One run per case can't separate isolation from sampling, so the next run should isolate the reviews too, and run each case 3 times.

## Three repeats per arm, every call isolated (2026-12-09 and 2026-12-10)

The 2026-12-09 comparison couldn't separate the trim from sampling, so both arms ran again with every call isolated, reviews included, and 3 times per case. Each day the arms ran interleaved (live r1, trim r1, live r2, and on), so time of day and quota drift hit both alike. Reviews and checks ran on Opus 5.5, grades on Sonnet 5.5, over the same 22 PRs. The "within-arm spread" below is the range of one arm's 3 repeats: what the instrument does to one prompt with nothing changed.

**Day 1 pitted the live prompt of 2026-12-09 against the trim.** `run.sh` was at `398705e`.

| Median (range) over 3 repeats | Live `2e9cf5c69994` | Trim `53c230ba28d0` |
|---|---|---|
| Recall: maintainer's reason named | 9/11 (9 to 10) | 10/11 (10 to 11) |
| Named as the first finding | 5 (5 to 6) | 7 (7 to 8) |
| Noise: clean PRs with a blocking finding | 4/11 (4 to 5) | 3/11 (2 to 3) |
| Blocking findings per clean PR | 0.36 (0.36 to 0.45) | 0.27 (0.18 to 0.27) |
| Noise PRs called mergeable | 5/11 (4 to 5) | 8/11 (7 to 8) |
| Review cost per PR | $0.30 ($0.29 to $0.32) | $0.30 ($0.30 to $0.30) |
| Turns per review | 13.6 (13.1 to 13.6) | 13.0 (12.8 to 13.3) |
| Finding checks, 3 repeats | 52: 46 CONFIRMED, 2 REFUTED, 2 PRE-EXISTING, 2 UNSURE | 44: 40 CONFIRMED, 2 REFUTED, 1 PRE-EXISTING, 1 UNSURE |

The trim's worst repeat beat the live prompt's best on noise, blocking findings per clean PR, and first-finding rank; recall overlapped. Isolation cut a review from $2.74 to $0.30, so the 16% cost gap from the single run was probably the ambient context; isolated, the arms cost the same.

**Then main moved mid-run.** `5b9751a` merged a minute after day 1 started. It added a pass that compares each new path with its peers for a skipped check. It also added a `Holds if:` ending for findings that rest on something outside the repo, with a matching HOLDS-IF verdict in the finding check and the grader. The trim was cut from the older prompt, so adopting it as-is would have dropped both. Day 2 rebased the trim onto them. The peers paragraph goes after the trim's houseguest-only checks, and the `Holds if:` sentence after its note on the separate checker. Both are verbatim except a dropped opening "Then". `run.sh` was at `7d53cf2`, plus the spend logging in this change.

| Median (range) over 3 repeats | Live `ca51aec493a6` (1,227 words) | Rebased trim `b33a781bb658` (770 words) |
|---|---|---|
| Recall: maintainer's reason named | 8/11 (8 to 11) | 9/11 (9 to 10) |
| Named as the first finding | 5 (5 to 8) | 7 (7 to 9) |
| Noise: clean PRs with a blocking finding | 5/11 (3 to 5) | 2/11 (2 to 3) |
| Blocking findings per clean PR | 0.45 (0.27 to 0.45) | 0.27 (0.18 to 0.27) |
| Noise PRs called mergeable | 6/11 (5 to 6) | 8/11 (7 to 9) |
| Review cost per PR | $0.30 ($0.29 to $0.30) | $0.29 ($0.29 to $0.30) |
| Verify cost per PR | $0.31 ($0.30 to $0.31) | $0.29 ($0.28 to $0.30) |
| Grade cost per PR | $0.02 | $0.02 |
| Turns per review | 13.0 (12.7 to 13.6) | 12.9 (12.4 to 13.2) |
| Finding checks, 3 repeats | 50: 37 CONFIRMED, 7 HOLDS-IF, 5 REFUTED, 1 PRE-EXISTING | 44: 27 CONFIRMED, 12 HOLDS-IF, 5 REFUTED |

Verify costs as much as the review, so one case costs about $0.62 end to end, and a 3-repeat, 2-arm run about $80.

**The trim holds about half as many clean PRs, and the gain repeats.** Each arm ran 33 clean PRs a day. The live prompt raised a blocking finding in 13 of them on both days; the trim, in 8 and then 7. ripgrep#3557 shows it most: the live prompt held it in 4 of 6 runs, the trim in 0 of 6. On day 2 the medians sit 3 apart while the arms' ranges are 2 and 1, though the trim's worst repeat (3) only ties the live prompt's best. Called-mergeable doesn't overlap on either day. The trim was adopted on that evidence. (On 2026-12-26 most of this gap turned out to come from a verify bug and the grader; see the next section.)

**Recall doesn't move.** Hits over all 33 recall runs per arm: 28 against 31 on day 1, 27 against 28 on day 2. The trim more often names the reason first (black#5222 ranks 1st in 4 of 6 trim runs, never in the live prompt's 6). It finds ripgrep#3414 in 3 of 6 runs against the live prompt's 1, and both arms miss bat#3431 in 2 of 6.

**The instrument moves a lot on one prompt.** The live prompt's recall ran 8, 11, 8 on day 2, a 3-case swing with nothing changed. Its outcome flipped between repeats on 9 of 22 cases on day 1 and 5 on day 2 (the trim: 3 and 7). Any single-run comparison in the sections above sits inside that swing. The trim draws more HOLDS-IF verdicts (12 against 7), which the grader counts as nits. I think that's the missing persona: with nothing pushing toward holds, its findings lean conditional, but these runs can't show why.

Every review, check, grade, and per-case spend (`review.meta.json`, with `verify` and `judge` stages from day 1's third repeat on) is in `evals/results/2026-12-09-{live,trim}-r{1,2,3}/` and `2026-12-10-{live,trim}-r{1,2,3}/`.

## Every finding checked (2026-12-26)

Every run above checked only the first Important finding in each review. `check_one` called `claude -p` inside the `while read` loop over findings. The CLI read the rest of the list from the loop's stdin as extra prompt text, so the loop ended after one pass. None of day 2's 264 reviews had a second check, and 27 of its 94 checks said a second finding was "pasted after the instructions." Later findings went to the grader unchecked. `b0b385f` gives the call `/dev/null` as stdin, with `tests/evalverify.sh` as the regression test. The bug came in with `4aa9555` on 2026-12-07.

Day 2's 6 runs went through verify, grade, and score again from their archived reviews, with `run.sh` at `b0b385f`. Main's grader had also changed since 2026-12-10 (`eafd47d`, `2d8e6a3`, `d02b7e7`), so each run went through twice. "Regraded" keeps the old one-check `checks.json` under today's grader. "All checked" adds the fix. The gap between the 2 columns is the bug alone.

| Median (range) over 3 repeats | Live, regraded | Live, all checked | Trim, regraded | Trim, all checked |
|---|---|---|---|---|
| Recall: maintainer's reason named | 8/11 (7 to 10) | 8/11 (7 to 10) | 9/11 (9 to 10) | 9/11 (8 to 9) |
| Named as the first finding | 5 (5 to 8) | 5 (4 to 8) | 7 (7 to 9) | 6 (6 to 7) |
| Noise: clean PRs with a blocking finding | 3/11 (3 to 3) | 2/11 (1 to 3) | 2/11 (1 to 4) | 2/11 (1 to 3) |
| Noise PRs called mergeable | 5/11 (5 to 7) | 7/11 (4 to 7) | 9/11 (7 to 10) | 9/11 (8 to 10) |
| Finding checks, 3 repeats | 50 | 129: 103 CONFIRMED, 15 HOLDS-IF, 6 REFUTED, 5 UNSURE | 44 | 100: 75 CONFIRMED, 19 HOLDS-IF, 6 REFUTED |
| Verify cost per PR | $0.31 | $0.44 ($0.44 to $0.46) | $0.29 | $0.38 ($0.37 to $0.40) |

**With every finding checked, the 2 arms hold the same number of clean PRs.** Over 33 clean-PR runs per arm, the live prompt held 13 on 2026-12-10, 9 under today's grader, and 6 with every finding checked. The trim held 7, 7, and 6. So the grader change and the bug together made the trim's lead on noise; neither prompt holds more clean PRs once both are fixed. ripgrep#3464 is held in 5 of the 6 runs, and bat#4076 and flask#6096 in 3 each.

**The mergeable verdict still separates them.** The trim calls 8 to 10 of 11 clean PRs mergeable, and the live prompt 4 to 7, so the ranges don't touch. Recall is 25 against 26 of 33 runs. The trim stays adopted: it's 457 words shorter, never scores worse here, and its reviews end on "merge" more often for PRs that merged. The 2026-12-10 reason for adopting it (half the holds) doesn't survive.

The checks cost $0.07 to $0.15 more per PR once every finding gets one, so a 3-repeat, 2-arm run now costs about $90. This rerun's verify and grade spend came to $59. The checks, grades, and scores are in `evals/results/2026-12-26-{live,trim}-r{1,2,3}/`, with the regraded copies in `2026-12-26-rejudge-{live,trim}-r{1,2,3}/`.

## The peers pass, ablated (2026-12-26)

`5b9751a` added a paragraph telling the reviewer to compare each new path with its peers and flag a check the peers run that the new path skips. It merged without a measurement, so this run took the live prompt at `40c6f00` and removed that one paragraph (179 words), changing nothing else. Both arms ran 3 times, interleaved (live r1, no-peers r1, live r2, and on), over the same 22 PRs: reviews and checks on Opus 5.5, grades on Sonnet 5.5.

| Median (range) over 3 repeats | Live `85f20c5708f4` (903 words) | No peers `9330de18fe73` (724 words) |
|---|---|---|
| Recall: maintainer's reason named | 9/11 (9 to 10) | 10/11 (8 to 10) |
| Named as the first finding | 8 (5 to 8) | 6 (6 to 7) |
| Noise: clean PRs with a blocking finding | 1/11 (1 to 2) | 2/11 (1 to 2) |
| Blocking findings per clean PR | 0.2 (0.1 to 0.2) | 0.2 (0.1 to 0.3) |
| Noise PRs called mergeable | 8/11 (8 to 8) | 8/11 (7 to 10) |
| Review cost per PR | $0.30 | $0.28 |
| Verify cost per PR | $0.28 | $0.28 |
| Turns per review | 11.8 | 10.9 |
| Finding checks, 3 repeats | 49: 30 CONFIRMED, 11 ARGUED, 5 HOLDS-IF, 2 REFUTED, 1 UNSURE | 54: 29 CONFIRMED, 19 ARGUED, 3 HOLDS-IF, 3 REFUTED |

**The paragraph moves no score.** Recall hits over all 33 runs per arm were 28 and 28. Clean-PR runs with a hold were 4 and 5. Every gap sits inside one arm's own range, and no case flips more than once between arms (ripgrep#3239 missed once without peers, ripgrep#3414 once with them).

**The reviewer compares with peers more, and it found one bug that way.** Reviews that mention a peer or sibling rose from 13 of 66 to 20 of 66. Only one finding took the paragraph's shape: in live r1, bat#3736's new help-color path (`app.rs:117`) skips the `NO_COLOR` gate that both peer color decisions run (`app.rs:458`, `clap_app.rs:22`), so `NO_COLOR=1 bat --help | cat` in MSYS2 now prints color. The check confirmed it. The other 5 runs on bat#3736 read the same line at `app.rs:458` without raising it, and the case was a recall hit in all 6 on the maintainer's real reason, so the grader had nothing to credit it against.

**So the corpus can't see this pass.** None of the 11 recall reasons is a check skipped against its peers, which is the class the paragraph targets. One true, confirmed, unscored finding in 33 runs, at 2 cents and 0.9 turns per review, is the whole measured effect. Keeping it is a judgment call on that one bug; a recall case whose maintainer reason is a skipped peer check would turn it into a measurement.

Every review, check, grade, and per-case spend is in `evals/results/2026-12-26-ablate-{live,nopeers}-r{1,2,3}/`. These runs predate `b0b385f`, so verify checked only the first Important finding in each review (see "Every finding checked"). Both arms shared that limit, so the comparison stands, but the noise rows count first-finding checks only.

**Then the corpus got 2 cases the pass targets.** Both are recall rows of kind `peer`, held because a new path skips a check its peers run:

- **gitea#40946:** the PR opens a team's repositories page to people outside the team. The API's team-repos list drops each repo the viewer can't access (`routers/api/v1/org/team.go:573-585`), and the web handler (`routers/web/org/teams.go:414`) doesn't. A gitea member asked on the first commit, "Can we reuse the API's per-repository permission check here?"
- **bat#3432:** the new `--help` path builds `Config { ..Default::default() }` with no theme. The normal path sets one from `theme_options()` (`src/bin/bat/app.rs:302`), so help ignores `--theme`, `BAT_THEME`, and the config file, which a collaborator flagged.

Both final heads carry something else. Gitea's later commits hold the fix, and a bot force-pushed bat's branch onto master. So a row can now name `head`, the commit the maintainer reviewed, and `as_of`, when they said it; `prep` builds that commit and uses the body as it stood then. Gitea's final body names the API check it copies, which would have handed the reviewer the answer.

| Same arms, 3 repeats each | Live | No peers |
|---|---|---|
| gitea#40946 hits (rank when hit) | 2/3 (1, 1) | 2/3 (1, 1) |
| bat#3432 hits (rank) | 3/3 (3, 6, 3) | 3/3 (4, 7, 3) |

**The reviewer finds skipped peer checks without the paragraph.** Both arms named both bugs at the same rate. Every gitea hit was the first finding, and every gitea review in both arms cites `GetTeamRepos` or `GetDoerRepoPermission`. Both gitea misses came from the second repeat, in both arms, and both led with the other leak the same member flagged on that commit: the team's member list, which the API gates with `reqOrgMembership` (`routers/api/v1/api.go:1857`). The key names only the repositories leak, so the grader counted those as misses; scored against both comments, each arm is 3/3. One no-peers review saw the repositories leak and dismissed it, reading the API as unfiltered.

So on 24 cases and 72 runs per arm, the peers paragraph changes no measured outcome, at about 2 cents and 0.9 turns per review. bat#3432 dates from 2025-10, before the model's training cutoff, so it may have been seen; gitea#40946 dates from 2026-12-17, after it. The 12 runs cost $11.69, and they're in `evals/results/2026-12-26-peer-cases-{live,nopeers}-r{1,2,3}/`.

## What to try next

- **Calibrate "blocking."** Blind, the reviewer holds 7 of 11 clean PRs, and the check refuted none of the 10 findings behind those holds. Most are "fix before you send" (a changelog placeholder, a branch target, a repro that won't run), which a guest should hear. Separating that from "blocks the merge" is a reporting question as much as a noise one.
- **Give the check something to refute.** A set of reviews with known-false findings (the 2026-10-26 ripgrep#3557 "unmerged PRs" claim is one) would test whether the check catches them. Done in `finding-check-evals.md` (2026-12-07): 12 findings of known truth, 3 runs each.
- **Give it the ledger.** The real flow hands the reviewer recon's notes, including issue threads and earlier rejected attempts. A recall set that includes thread-only reasons would test that path.
- **Run each case 3 times.** One run per PR can't separate a real change from sampling noise, and the 2026-10-31 to 2026-11-09 gap is exactly that size. Done on 2026-12-09 and 2026-12-10: one prompt's recall swings 3 cases between repeats, so 3 is a floor.

## Caveats

- 23 PRs, 4 repos, and one run each make a directional sample. One flipped PR moves recall by 8 points and noise by 9.
- The `claude` CLI on this machine wasn't logged in, so `run.sh review` and `run.sh judge` haven't run end to end. This baseline used the same prompt files through Claude Code subagents: the `houseguest:maintainer-review` agent for reviews, and a Sonnet agent for each batch of grades. Those reviewers had network tools. Their prompt forbade network use, and an audit of all 281 tool calls found no network call (`review.meta.json` in each case).
- The reviewer gets no ledger, since these PRs weren't made with houseguest. In real use it gets recon, the intent check, and the proof. Those would help with "this already exists" reasons, and would likely change some noise findings.
- The grader is a model grading a model. For the recall set it sees the maintainer's reason and counts a match "in substance." Its blocking-or-nit call is a judgment, and it flagged the close ones in its notes (ripgrep#3557's benchmark finding, for one).
- One person curated the corpus and wrote each `expect` line. A different curator would pick different PRs, and probably harder ones.
- The body is the PR's final body. Authors edited 4 of the 23 after opening, 3 of them within 80 minutes and black#5521 12 days later; nobody else edited any. An edit made in answer to review would leak, and black#5521's might be one.
