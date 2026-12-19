# What ossperf.com teaches about performance PRs

Daniel Lockyer's [ossperf.com](https://ossperf.com) lists 90 performance PRs across 24 repos, and 77 of them merged. The site shows only the wins and the open PRs. Searching GitHub turned up 71 more of his PRs since 2026-10-01: robustness fixes, chores, staging PRs on his own forks, and 31 closed ones. This page reads all 161 to learn how a stranger's perf PR gets merged, and what got his rejected.

The per-PR notes live in `research/ossperf/`, one file per cluster:

| File | Cluster | PRs |
|---|---|---|
| `otel-js.md` | open-telemetry/opentelemetry-js | 21 upstream, 11 fork |
| `contrib-runtimes.md` | OTel contrib and collector, Node, amaro, lz4, LLVM, zlib-ng, Playwright, plus fork-only zstd, moby, undici, hono | 20 upstream, about 20 fork |
| `git.md` | git/git via GitGitGadget and the mailing list | 3 upstream, 8 fork |
| `ci-tooling.md` | CI speedups in 14 small and mid-sized repos | 33 upstream, 8 fork |
| `ghost-gumroad.md` | Ghost (2019 to 2025) and Gumroad (2025) | 40, plus 8 closed Gumroad PRs |

Data came from `gh pr view`, `gh pr diff`, the review-comment API, lore.kernel.org threads, and his X posts, all read on 2026-12-19. Every quote and number below was checked against those sources. A claim about why he dropped something is my inference unless a comment says so.

## Take-homes

1. **The merged PRs delete work from one function and prove it on an instrument that can't be argued with.** Every merged change in the OTel, Node, and contrib clusters touches 3 to 55 lines in one function, makes one equivalence argument a reviewer can check from the diff, and measures with retired instructions or the repo's own benchmark. Nothing over about 120 changed lines has merged.
2. **The rejections share 3 causes: bundling, adding a parallel implementation, and skipping the repo's process.** He withdrew most of them himself before a maintainer had to, which kept his credit with each reviewer intact.
3. **Rigor came from the method, and it dropped when the assistant changed.** The 2026-11 PRs written with Claude Opus pinned a core, named a baseline SHA, and counted instructions. The 2026-12-12 PRs written with Gemini 4 Neon fell back to in-process ops/s against mocks, and 3 of them carried real bugs that only Copilot caught. Three days later OTel JS merged an `AGENTS.md` whose PR body reads "Agents runnin' wild."

## How he picks targets

He picks targets 3 ways, and each comes with the license to send unsolicited PRs.

- **A maintainer's tracking issue.** 13 of the 18 merged OTel JS bodies say `Refs #6100`, maryliag's open "Performance improvements" issue from 2025-11-12, which asks for benchmarks and then fixes. That reference turns a cold PR into an answer to a request.
- **A public call.** On 2026-11-15 he posted "Any OSS projects struggling with their CI speed/cost atm?" and got 31 replies. Every reply that named a repo got a PR, most within hours. Then he posted the skiffr result (one line, 65% less CI time, 250 likes), and that post brought in more repos. The owners asked for the help, so the PRs arrived wanted.
- **A profile of software he already runs.** At Ghost and Gumroad he worked from production flame graphs and `rack-mini-profiler`. His first Gumroad PRs (#276, #323) turned profiling on in production before he fixed anything.

None of his 9 GitHub sponsors owns a repo he sent PRs to. The flow runs the other way: PRs feed posts, posts grow the audience, and the audience brings sponsors and runner-vendor credits.

## How he finds the slow spot

The same method shows up in every cluster: profile, find the wide frame, delete the work.

- **Libraries:** a CPU profile of a realistic workload names the function and its share. The bodies cite it ("`Array.from` at 4.7% of CPU", rolldown's `__toESM` getter at "9.4% of samples"). He skipped undici's search tree once its profile share came in at 1.6%, which caps any end-to-end gain under 1%.
- **CI:** read the per-step timings of one recent run, find the job everything waits on, then look for the tell. The tells he acted on were "using 1 worker", the same test count printed twice, a step repeated in all 15 matrix cells, the two slowest tests taking exactly the 5 s rate-limit sleep, and a cache restore that never hits.
- **Native code:** `perf` on a real workload (pack-objects on a real repo, the silesia corpus for zlib-ng), then the inner loop.

After the first fix lands, he sweeps. The same mechanism goes to every other place it applies, and each follow-up PR opens by pointing at the merged twin:

| Sweep | PRs | Size |
|---|---|---|
| `Object.entries` to an index loop over `Object.keys` | otel-js 6514, 6516, 7353, 7403 | 5 to 6 lines |
| `import * as api` to named imports (removes CJS `__toESM` getters) | otel-js 7355, 7402, contrib 3941 | renames only |
| Primitive fast path before a generic validator | otel-js 7356, 7361 | 10 to 29 lines |
| Short-circuit a builtin the input can't need (`%` before `decodeURIComponent`) | otel-js 7432, 7409 | 9 to 23 lines |
| `hrTime()` tuples to a `performance.now()` delta | otel-js 7470, contrib 4007 | 26 lines |
| Lazy `require` for a module only one route uses | Ghost 11337, 13608, 13645, 20439, 20669 | under 30 lines |
| Run tests on the cores the runner has | skiffr 296, Medusa 12434, get-based 1745, composer 309 | 1 to 60 lines |

The precedent does the persuading. 7355 merged 57 minutes after it opened, approved with "thanks!", and 7353 merged after 8.5 hours with "looks good; thank you! :)".

## What the merged PRs have in common

- **One function, one argument.** The body states the equivalence in words before any number: "`Object.keys` and `Object.entries` return the same keys in the same order." It also names which edge cases still take the old path.
- **Callers and frequency first.** "Runs twice for every span started with attributes" tells a reviewer how much the function matters before the benchmark does.
- **Characterization tests.** New tests "pass on `main` and on this branch", so they pin the old behavior instead of describing the new code.
- **The repo's own instrument.** Node's `benchmark/compare.js`, lz4's `fullbench-compare.sh`, Go's `benchstat`, OTel's `test:bench`. The upstream version of 7385 added the `test:bench` numbers its fork draft lacked.
- **A fix to the instrument first.** Collector #16510 repaired benchmarks that failed on `main` before he claimed any speedup in that package. #16512 then fixed a benchmark that spent 7.63 s recomputing its own byte limit.
- **Fast turnaround on chores.** Each OTel PR gets its changelog commit 13 to 33 seconds after opening, since the entry needs the PR number, so that step is scripted. He resolved merge conflicts within 22 minutes to 3 hours.

## Proof: what made a number believable

His bar rose over the year, and the rejections track the points where it slipped.

- **Pick the instrument by the noise.** From otel-js 7361 on, the headline is `perf stat` retired instructions and cycles, pinned to one core with `taskset`, with before and after builds alternated over 3 rounds. He says why: wall-clock noise of 5% to 10% was as large as the effect. Instruction counts barely move between runs or machines, so a reviewer can trust them without rerunning anything.
- **Subtract the harness.** Several bodies subtract a run with zero spans or zero log lines, so the number is the library's own cost.
- **Report each build separately.** OTel reports CommonJS and ESM in separate columns after 7355 showed they diverge, and says when ESM shouldn't move.
- **Scope the claim by input.** lz4 #2311 claims 18x to 31x only "for inputs < LZ4_minLength" and shows inputs of 13 bytes and up as flat. The one scoping miss cost him: amaro #543 said ASCII input skips the walk "completely", and the maintainer found a +5.3% regression on input with an early syntax error.
- **Explain every null row.** "No change is expected there" appears in nearly every November body. He keeps failed variants in the body (7387's inlined fast path that didn't help) and leaves out a suite whose noise exceeds the effect (7386).
- **Use 2 compilers and 2 CPUs for native code.** Git #2367 v1 claimed -23.3% from one GCC 13.3 build on one Zen 5 box. Patrick Steinhardt reran it and got -0.7% for the first patch, and Daniel traced that gain to GCC 13.3 codegen and dropped it. v3 reports GCC 15.2 on Zen 5 and Zen 2 (-17.2% and -11.6%) with the 8-byte variant beside it, and Junio marked it "ready for 'next'".
- **Take the simpler code when it measures the same.** Patrick replaced the `__builtin_ctzll` and endianness `#if` ladder with a 6-line `memcmp()` loop. Daniel adopted it and credited it with `Helped-by:`, and nobody asked about alignment again.

## Copy: the body he converged on

He fills the repo's template and adds one `## Benchmarks` section, at 1,900 to 3,850 characters, with tables and no collapsed blocks. The OTel order is:

1. Which problem: `Refs #6100`, then who calls the function, how often, and its profile share.
2. The change: the mechanism in 1 to 3 sentences, the equivalence argument, and the tests that pass on both `main` and the branch.
3. Benchmarks: Node version, core pinning, baseline SHA, workload, rounds, then a before/after table and a line saying whether the ranges separated.
4. The template's checkboxes, with "no behaviour change" stated.

Titles name the mechanism, never the speedup ("decode hex IDs with a lookup table"). The headline number lives on ossperf.com, not in the title.

He adapts to each project's culture, and the misses came where he didn't:

- **lz4:** follows its `AGENTS.md` nearly clause by clause: dev branch, C90, `fullbench-compare.sh`, a `NEWS` line.
- **Node:** `subsystem: lowercase` titles, DCO sign-off, an AI disclosure per Node's policy, and lineage cited by commit hash.
- **Git:** the commit message is the whole submission, with context first, then the observation, the change in the imperative, and the evidence in plain text. On GitGitGadget the PR body only carries the "changes since vN" notes.
- **LLVM:** retired instructions and byte-identical object files, but no AI disclosure, which LLVM's policy requires.

## What didn't work

| Attempt | What happened | Lesson |
|---|---|---|
| contrib #3938, express layers | 4 micro-changes in one PR got no review in 10 days. He closed it and refiled 2 pieces as #3973 (+8/-3) and #3998 (+6/-2), which merged in 6 days and 18 hours | One change per PR. A bundle costs the reviewer more than all its parts together |
| otel-js #7471, gRPC server path | 4 changes in 140 lines. Copilot found a config-semantics change and a test hook leaking into other suites. He withdrew it 7.7 hours after opening | Same as above, and a bot review is a free first reader |
| otel-js #7431, regex-free `traceparent` parser | Withdrawn after 31 minutes. It added a second parser beside the regex for a header that matters for security, and its control row moved +29% on unchanged code | A parallel implementation is a maintenance cost, not a speedup. A moving control means the instrument is broken |
| Fork #6 and #11, hand-rolled URL classifiers | Never sent. Both skip redaction work on a guess, where a false negative leaks secrets into telemetry; #11's browser tests never ran | Fast paths on security-relevant parsing need a differential test against the platform parser, or they stay home |
| playwright #44859 | Closed in 47 minutes: "Please start with filing an issue as per contributors' guide." Playwright's bot later wrote the same fix, and 2 follow-up issues were closed as speculative | Read CONTRIBUTING before the first PR in a repo, and argue from a real user's workload, not synthetic scale |
| node #66637 | He left addaleax's "why" unanswered for 18 days, then closed it. Another contributor deleted the dead flag instead of fixing its index, and that merged in 2 days | Answer every review question. When a fix leaves a feature with no caller, delete the feature |
| llvm #251998 | Correct and measured, but a reviewer said the legacy pass manager should be retired, not improved | Check where a subsystem is heading before profiling it |
| Git #2369 v2 | Resent without replying to review. Patrick: "This encourages human interaction, which we value quite a bit in this community." It still queued | On a mailing list, reply to every review mail before resending |
| composer-installer #309, ParaTest | His biggest CI win (2.1x on Windows) stalled. jrfnl worried that CI would differ from local runs and that the tool sits outside `composer.json` | A new tool is a maintenance decision, not a speed decision. Low-risk PRs merged first (#307, #308) |
| otel-js #7468, contrib #4004, #4007 | Gemini-era PRs measured in-process against mocks. Copilot found a `this`-binding regression, a quadratic scan, and a dropped port 0 | The benchmark method is part of the proof. When it weakens, bugs ship |
| Ghost #10758 (2019) | Reverted 5 days after merge (`3229de75f`): the native `rsa-keypair` dependency broke installs. The fix that stuck generated the keypair lazily | A native dependency is a portability cost. Doing the work later beats doing it faster |
| Gumroad #326, #391, #397, #442 | 4 closed attempts to cache or restructure the analytics dashboard before #398, a 2-line `EXISTS` rewrite, merged | The closed attempts added layers. The merged one deleted work |
| Gumroad #765 | Merged, then contributed to a 73.3 s production query in 2026-08 (#7188): a second nested `includes` chain joined into a paginated query | On a paginated relation, preload after the page query instead of joining into it |

Measured-and-dropped attempts also belong here, because each one is written into a PR body. They include a cross-run Composer cache (+1% to -3%), his own `github-actions-hacks` action on ontos (checkout went from 2.06 s to 2.35 s), 8 ParaTest workers instead of 4, and fork #9's `parseHostHeader` change, which measured as noise once he split it from fork #7.

## The fork as a staging area

He opens a PR against his own fork before going upstream. Nobody else reviews these; he uses them to:

- **Preview the rendered diff and body.**
- **Rewrite an agent's draft into the repo's template.**
- **Split a combined change to attribute the gain.** Fork #7 became #8 and #9, and only #8 went up.
- **Park experiments.**

Fork #3, "experiment: make span creation 2-4x cheaper", is a hillclimb table with one commit per step, measured against the step before. It ends at 2.1x fewer cycles for a bare span. Its own Compatibility section lists the steps that change observable behavior, and only step 1 went upstream (7354).

The habit was optional: 14 of his 18 merged OTel JS PRs had no fork twin. It earned its keep on bundled or agent-drafted work. Two cautions came out of it: a stale fork base made the lz4 staging diff show 20 upstream commits as his, and trimming 3974 for upstream dropped an honest "indistinguishable from noise" line.

## What houseguest should take from this

Most of houseguest's proof and copy rules already match what worked here: red-green, one concern per PR, the limits sentence, matching the repo's template, and the hillclimb log. These were the gaps. Each one below landed in the named reference file, except the issue-first half of item 5: recon's "Ask first" already sends a repo with a required issue or discussion to ASK.

1. **`proof.md`, Performance: choose the instrument by the noise.** When wall-clock spread is comparable to the expected effect, measure retired instructions and cycles with `perf stat` on a pinned core. Subtract a zero-work run, and alternate builds across rounds. Today the section asks for 10 wall-clock runs with median and spread, which can't see a 5% change under 10% noise.
2. **`proof.md`, Performance: a control row that moves means the instrument is broken.** Run one benchmark row that exercises unchanged code. If it moves outside the noise, stop and fix the instrument before claiming anything (7431).
3. **`proof.md`, native code: 2 compilers and 2 CPU generations** before posting a number, plus the ablation that justifies each design choice (Git #2367).
4. **`sweeps.md`: add the JS hot-path sweeps** from the table above (`Object.entries` in hot loops, namespace imports compiled to CJS getters, primitive fast paths, builtin short-circuits), each with "cite the merged twin" in the PR copy. Also add the CI sweeps from `ci-tooling.md` (lint once, use the runner's cores, sysmon coverage, skip replayed sleeps, seed caches where consumers read them).
5. **`recon.md`: check subsystem direction and issue-first rules before profiling.** The LLVM and Playwright losses both cost a full PR's work. A grep for "deprecated", "legacy", and "retire" around the target, plus a read of CONTRIBUTING's issue-first clause, catches both.
6. **`recon.md`, Demand signals: a maintainer's tracking issue is the license.** Cite it on line 1 of the body, as `Refs #6100` did for 13 merges.
7. **`pr-copy.md`: state the equivalence argument in words before any number,** and name callers and frequency first. Reviewers approved 7353 and 7355 without rerunning anything because the argument was checkable on sight.
8. **`harvest.md`: the parked-hillclimb pattern.** Fork #3 shows `harvest.md`'s "build big at home, post small upstream" working as intended. The steps that preserve behavior go up one at a time, and the rest wait for a design issue.

The 2026-12-16 `AGENTS.md` in OTel JS sharpens the one risk in this playbook. It tells agents to ask the human for each section of the PR body and use their answers verbatim, and it asks contributors to agree on an approach in an issue before any non-trivial change. A run of 19 PRs in 26 days, which slipped once the assistant changed, is part of what that file answers. Houseguest's maintainer-review pass and red-green proof are what would have caught 7468's `this` bug before Copilot did.
