# CI and tooling speedups: Daniel Lockyer, Nov-Dec 2026

Cluster: 33 PRs across 14 small and mid-sized repos, plus 5 runnersbench PRs in his own org and 8 staging PRs on his own forks. ossperf.com files 15 of them under "CI & Tooling". Data: `prs/*.json`, `.diff`, `.review_comments.json`, plus `gh run list` timings and his X threads (fetched with fxtwitter on 2026-12-19).

## How the targets were picked: one tweet

Most of this cluster traces to a single post. On 2026-11-15 at 20:39 UTC he tweeted "Any OSS projects struggling with their CI speed/cost atm? May take a look tomorrow" (57.7k views, 31 replies). Every reply that named a repo got a PR, most within hours:

| Reply (X handle) | Repo | His answer |
|---|---|---|
| @leodev (Leo, `leoisadev1`, opencoredev org) | email-sdk, social-sdk, sandbox-sdk | sandbox-sdk#58 the same night ("quick fix for tonight"), then email-sdk#332, #333, social-sdk#166 within 30 min |
| @ElkimXOC (`elkimek`) | get-based | #1744 and #1745 ("Presents for you"), 12 days later |
| @dipxsyy (`DeepanshuMishraa`) | leaf | #41 and #42 ("Your Rust cache was never used") |
| @foundmalek (`FindMalek`) | skiffr | #296, after filing issue #295 himself, which links the tweet |
| @ImLunaHey (Luna, `lucid-softworks`) | lumen | #44 ("curious if you can find anything i've missed") |
| @dblockdotorg (`dblock`), in replies to the follow-up | dylint-spellcheck | #33, #34, #35 ("3 PRs for you :)") |

Replies he didn't act on (as far as GitHub shows): iyilang/iyi (he asked for their monthly bill and minutes: "200K minutes and 7K runs"), optics-framework, omnivision-solutions/tuti, G3root/feeblo, airgradienthq. Two runner vendors replied offering free compute (@benchaupt for Synteq, @lox for Buildkite), which feeds his runnersbench project.

On 2026-11-16 at 12:47 UTC he posted the skiffr result as a quote tweet: "a one line change reduced their CI time by 65%! PR'd and merged" with a screenshot (250 likes, 29.7k views). A reply guessed the cause immediately: Playwright's starter config ships `workers: process.env.CI ? 1 : undefined`. He answered "bingo". That post pulled in dblock.

Medusa came second-hand. Luna (lumen's owner, from the first thread) started an agent-driven Medusa revival on 2026-11-29 and has opened 112 Medusa PRs since. Daniel's 5 PRs landed 2026-12-01, two days into it, and Luna wrote the only substantive review comments on them. A faster Medusa CI pays off directly for someone pushing 20+ PRs a day through it.

Not traced: PHPCSStandards/composer-installer (2026-11-17), TechsioCZ/ontos (2026-11-28), coollabsio/orbit (fork PR, 2026-11-28), Shpigford/nurb (fork PRs, 2026-12-09). None of them appears in the first page of replies to either tweet; quote tweets or DMs are likely but unverified. The ontos thread also shows him testing his own `lockyer-labs/github-actions-hacks` action there.

### Sponsors versus targets

The 9 GitHub sponsors (2026-12-19, via GraphQL): Neon Open Source Treasury (Databricks Neon), spaceemotion (Leonie, novelcrafter), Flo4604 (Unkey org member), unkeyed (Unkey), ErickJ3, aatran14, naaiyy, coreloadhq, htmlcsstoimage. The site also credits "OpenAI Codex for OSS" and "Grok Builders" as supporters. No repo in this cluster belongs to a sponsor or a sponsor's org. The targets are people who answered a public call, which says the sponsorship pays for reach rather than buying specific PRs. The pattern runs the other way: the PRs feed the tweets, the tweets grow the audience, and the audience brings sponsors and vendor credits.

## Per-PR notes

### pymedusa/Medusa (Python, GitHub Actions, 15-cell OS x Python matrix)

All 5 opened 2026-12-01 between 09:28 and 09:55 UTC, 27 minutes for five PRs, all from one example run ([46601038071](https://github.com/pymedusa/Medusa/actions/runs/46601038071)). All five merged by `medariox` on 2026-12-04 between 21:37 and 23:24, about 3.5 days later, with no maintainer comments. Every body keeps the repo's PR template checkboxes (based on DEVELOP, "split up big PRs", read CONTRIBUTING), then uses What / Why / Changes / Testing headings.

Visible effect: Backend tests runs (createdAt to updatedAt, so queue time is included) averaged 11 to 15 minutes on 2026-12-02 and 2026-12-03 and about 2 minutes from 2026-12-05 on (22 PR runs on 12-05 at a 2.0 m mean). The queue is confounded by Luna's PR flood, so this overstates his share; the per-step numbers in the bodies are the cleaner claim.

**#12433 ci: run Flake8 once in a dedicated job** (+195 -191, 4 files)
- Change: moves Flake8 out of all 15 matrix jobs into one `lint` job on Ubuntu, Python 3.10, via `uv run --with-requirements`. Moves the ignore list from `[tool:pytest] flake8-ignore` into `[flake8]` with `per-file-ignores`, drops `pytest-flake8`.
- Found by: reading per-step timings of one run. The Flake8 step took 18 to 41 s in every cell, about 7 runner-minutes per run, and ran last so it also padded the slowest job.
- Proof: 7 min billable per run from the example run; local `flake8 medusa` 2.5 s vs 33 s through `pytest --flake8` (flake8 parallelizes across files). Injected a violation to show every plugin still fires and per-file ignores still apply.
- Justified the version choice: 3.10 is the minimum supported Python, and tox's `[gh-actions]` already linted only on 3.10.
- Review: Luna caught that `extend-ignore` keeps Flake8's default ignores, so E226 (`1+2`) silently stopped failing. He switched to an explicit `ignore` list within 7 hours and proved `value = 1+2` now reports E226.
- Verdict: merged. The config migration was the risky part, and the reviewer found the one regression.

**#12434 ci: run backend tests in parallel with pytest-xdist** (+9 -3)
- Change: adds `pytest-xdist==3.8.0`, passes `-n auto`.
- Found by: same run. The test step was 40 to 98 s per job and ran on one core of a 4-vCPU (3 on macOS) runner.
- Proof: 4 local parallel runs each on 3.10 and 3.14, all 1769 passed, 1 xfailed; coverage identical (39.28%) because pytest-cov merges workers. 3.14: 35.3 s to 23.5 s; 3.12: 61.9 s to 34.4 s. Said plainly that the 3-4 CPU runners would differ.
- Named the next fix in the body: a hard-coded `time.sleep(5)` in the rarbg provider (became #12435).
- Review: first CI run failed. Luna diagnosed a shared-directory init race in `tests/legacy/test_lib.py` (every worker initializes the same log dir) and reproduced it. Fix commit "test: isolate legacy runtime directories in each pytest process" gives each process a `tempfile.mkdtemp` and `atexit` cleanup.
- Verdict: merged. What didn't work at first: he tested locally on a fast machine where the race didn't fire; CI did.

**#12435 test(providers): skip rate-limit sleeps when replaying search cassettes** (+6 -1)
- Change: patches `time.sleep` during VCR cassette replay only; recording mode still sleeps.
- Found by: the slowest-tests list. `test_rarbg_daily_search` and `test_rarbg_backlog_search` took about 5 s each, the two slowest tests on every OS, because the provider sleeps 5 s for its rate limit even when the cassette means no request goes out.
- Proof: provider tests 26 passed in 2.5 s; full suite 1769 passed.
- Verdict: merged untouched. The test-only change, with provider code left alone, removes the review risk.

**#12436 ci: use the sys.monitoring coverage core on Python 3.12+** (+3 -0)
- Change: `COVERAGE_CORE: sysmon` env on the test step, empty on 3.10 and 3.11.
- Found by: comparing the suite with and without `--cov` locally (27 s vs 52 s). Coverage doubling runtime is the tell.
- Proof: table, 3.12: 60.9 s to 35.7 s; 3.10: 64.1 s to 62.4 s (falls back and warns, hence the version gate). Line rate identical, 0.3927. actionlint clean.
- Verdict: merged first of the five. Three lines, one table, the docs link for the coverage core.

**#12437 ci: run pytest directly instead of through setup.py** (+4 -30)
- Change: `uv run pytest ...` in workflow and tox; deletes the custom `PyTest` command class, `tests_require`, `cmdclass`. Comments the `setuptools==68.0.0` pin.
- Found by: setuptools deprecation warnings and egg-info/manifest work in every log (1 to 4 s per job), plus the knowledge that `setup.py test` is removed upstream.
- Proof: fresh envs on 3.10 and 3.12, 1769 passed, same coverage; `uv build --sdist` still works. Tried removing the setuptools pin, found `pytest-tornado` 0.8.1 imports `pkg_resources`, so kept the pin and documented why.
- Speed claim is honest and small ("about 0.7 s locally"); the stronger reasons are correctness (`-a` split arguments on spaces) and future-proofing. The site lists it as "-1-4s startup per CI job".
- Verdict: merged last.

Splitting: one PR per mechanism (lint placement, parallelism, test sleep, coverage tracer, runner invocation). Each is independently revertable and reviewable in a minute, and they stack (later diffs already contain earlier lines, e.g. #12433's context shows the `COVERAGE_CORE` line from #12436).

### PHPCSStandards/composer-installer (PHP, Ubuntu + Windows matrix, maintainer jrfnl)

Staged first on his fork: daniellockyer/composer-installer#1 (cache experiment) and #2 (deadlock fix plus ParaTest), both opened and closed 2026-11-17 with "Experiment done; continued upstream in ...#307/#309". The fork gives him real CI numbers without spamming the upstream Actions tab.

**#307 GH Actions: share the Composer cache between integration tests** (+9 -0 final)
- Change: `tests/bootstrap.php` sets `COMPOSER_CACHE_DIR` to a gitignored `.cache/composer` with `putenv()`, unless already set.
- Found by: reading `TestCase::createTestEnvironment()`. A fresh `COMPOSER_HOME` per test also gives each test an empty cache, so every test re-downloads Packagist metadata and PHPCS archives.
- Proof: fork run vs median of 5 recent main runs. Ubuntu 2-3 min to 1-2 min per job (about 31% in total); Windows 10-13 min to 8-12 min, and he said outright that the Windows gain sits inside run-to-run noise. Also reported a negative result: persisting the cache across runs with `actions/cache` changed total time by -3% Ubuntu, +1% Windows, so he removed it.
- Review: jrfnl replied in 1.5 h ("Nice find!") with two design questions: set it from the bootstrap so local contributors benefit too, and cache it across CI runs. He did both within 25 min (originally he'd set it only in the workflow), then argued the cache key with data and agreed to drop the CI cache. jrfnl verified on her own Windows box. Merged 2026-11-21 after waiting days for the second maintainer (Potherca) to approve.
- Verdict: merged. The maintainer improved the design; he took it fast and measured the part that didn't pay.

**#308 Tests: prevent a pipe deadlock when running CLI commands** (+29 -11)
- Change: `executeCliCommand()` writes stdout and stderr to temp files instead of pipes; adds `timeout-minutes: 60` to the job.
- Found by: Windows PHP 8.6 jobs hanging until the 6-hour kill (three linked runs). His ParaTest experiment triggered the hang often, so he diagnosed it: the code read all of stdout before stderr, so a child that filled the small Windows stderr buffer with deprecation notices blocked forever.
- Proof: local repro with a command writing 200 KB to stderr hangs on the old code, returns on the new. Fork run green.
- Review: jrfnl saw no speedup on her machine but accepted it because it fixes the hangs in issue #297. Pushed the timeout from 30 to 60 min since some full jobs approach 30. Merged 2026-11-21 with a request: put the PR reasoning in commit messages, since platforms die and `git blame` reaches commits.
- Verdict: merged. Not on ossperf.com, because it's robustness rather than speed.

**#309 GH Actions: run the integration tests in parallel with ParaTest** (+34 -3), OPEN
- Change: ParaTest with 4 processes on PHP 7.3+, per-worker temp and artifact dirs keyed on `TEST_TOKEN`; ParaTest added in the workflow via `composer require --dev --no-update`, since it can't go in `require-dev` while PHP 7.2 is supported.
- Proof: this PR's run vs the two main runs after #307 and #308. Windows 10.1 to 4.8 min median per job (169 to 80 min total), Ubuntu 1.7 to 0.6 min (31 to 13 min). Explained why `--functional` mode is unsafe (random PHPCS versions in data providers would silently drop tests) and that 8 processes matched 4.
- Review: jrfnl, after "contemplating for the past few days", leans no: CI would differ from local runs, contributors can't reproduce it, failures get harder to attribute, ParaTest's PHPUnit support churns per patch, and "ParaTest clearly accepts GenAI PRs". Wants a second opinion. No reply from him since.
- Verdict: stalled. This is the one real rejection signal in the cluster. The speedup was the biggest of the three, and it lost on maintainability: a tool outside `composer.json` that only CI runs. The site still lists it with "2.1x Windows / 2.4x Ubuntu".

### TechsioCZ/ontos#1749 perf(quality-audit): cut the audit step from ~3m30s to ~50s

- Change (his commit): makes the knip-model build cheaper per file: skip subprocess evidence unless the file imports `child_process` or `effect/process`, replace `Schema.is` per AST child with `Predicate` guards, cache parent maps per program. The maintainer `BleedingDev` added a second commit (co-authored with Claude) that forks the model build so jscpd and fallow run alongside it.
- Found by: the Quality Audit job spends most of ~4 min building the knip model on one thread before any analyzer starts (profiling the step).
- Proof: 6 earlier main runs, step median 206 s (137-232); final commit 54, 71, 50 s; outputs compared entry-for-entry (16,463 entries identical).
- What didn't work: he also added `lockyer-labs/github-actions-hacks` v0.5.0 (his own runner-tuning action) to three workflows. CodeRabbit's walkthrough still describes it. Measured over 26 jobs with vs 112 without, checkout file writes went 2.06 s to 2.35 s (16.5k files is too few for parallel checkout), apt-get was in the noise, no Docker builds. The final body records it as tried and removed.
- Review: CodeRabbit flagged that the substring guard would miss an escaped specifier like `'node:child_\u0070rocess'`; fixed by reading parsed imports, with a regression test. Merged 2026-12-11, 13 days after opening, by BleedingDev, who rewrote the body ("Daniel's commit").
- Verdict: merged as a collaboration. The maintainer took the idea further rather than reviewing it.

### elkimek/get-based (Svelte/Vite, `prepare` job gates everything)

Both opened 2026-11-28 08:42, merged 09:06, 24 minutes, no comments. The maintainer had asked for it in the tweet thread.

**#1744 Skip TypeScript parsing for Kit modules without import.meta** (+10 -0)
- Change: before creating a TypeScript 7 API project per module to look for `import.meta.url`, return early when the source lacks the word `meta`. Argues soundness from the spec: `meta` in `import.meta` cannot be written with Unicode escapes (early error), so the literal word is always present.
- Found by: Vite's own per-plugin timing report put this hook at 86-97% of each of the four builds; only 20 of 1,866 sources contain `import.meta`.
- Proof: CI baseline step 3m00s; local A/B pinned with `taskset -c 0-3` to mimic `ubuntu-latest`, 423 s to 83 s; then a same-day CI control: #1745's run (without this change) vs this run, step 3m25s to 53s. Compared all 1,066 output files: `_app/immutable` byte-identical, explained every remaining difference (build ID and what derives from it). Test for `import /* c */ . meta\n.url` and for `metadata` staying untouched.
- Verdict: merged. A one-line text prefilter in front of an expensive parser, backed by a spec argument and byte-equal output.

**#1745 Run quality guardrail syntax checks concurrently** (+43 -31)
- Change: `node --check` over 2,282 files ran as sequential `execFileSync`; now up to `os.availableParallelism()` async children, results collected by index so failure output keeps the same order and cap.
- Found by: CI timestamps: `npm run quality` took 52 s of an 80 s step, almost all in the syntax check.
- Proof: local 116.2/116.4 s to 32.5/32.7 s (3.6x); CI control via #1744's run: 75.3 s to 24.3 s. Planted failing files of each kind to prove identical error output.
- Verdict: merged. The two PRs were opened together so each served as the other's control run. That's a neat trick: siblings off the same base give you a free same-day A/B on hosted CI.

### lucid-softworks/lumen#44 ci(jit): build Intel macOS tests on Apple Silicon and shard the run (+62 -1)
- Change: a `build-intel` job on `macos-latest` cross-compiles test binaries for `x86_64-apple-darwin` and packs them with `cargo nextest archive`; `test-intel` on `macos-15-intel` runs 3 shards with `--partition count:N/3`, no toolchain needed.
- Found by: `macos-15-intel` was the slowest JIT job, its 4 Intel cores spending 160-270 s compiling. He checked it's safe to build elsewhere: no `build.rs`, fixtures via `include_str!`, no runtime file reads, subprocess tests use `current_exe()`.
- Proof: cold-cache fork runs, Intel compile 177 s to 99 s, whole run 279 s to 229 s. Admitted sharding helps less than moving the compile and that 2 shards would likely do as well with one less runner. Explained why the repo's kache isn't used in the new job.
- Review: none on GitHub; Luna merged in 14.5 h. As of 2026-12-19 the workflow still uses `nextest archive` and `--partition count:N/3`, and Luna extended it (falls back to Intel on a re-run attempt when the arm64 pool is unavailable).
- Verdict: merged and kept.

### DeepanshuMishraa/leaf (Rust, release workflow on tags)

**#41 Move CI actions to their Node 24 releases** (+6 -6)
- Chore: checkout v4 to v7, upload-artifact v4 to v7, download-artifact v4 to v8, each breaking change checked against how the workflow uses it (pattern downloads, digest-mismatch failure). Merged in 7 minutes ("thanks daniel :)"). Not on the site.

**#42 Speed up releases: reuse the Rust cache and run tests beside the builds** (+37 -16, stacked on #41)
- Change: tag runs can only restore caches saved on the default branch, and nothing ever saved there, so every release built cold. The workflow now also runs (without publishing) on `main` when Cargo files or the workflow change, plus weekly, to seed the cache; tests run in parallel with builds after a quick version-check job.
- Found by: knowing GitHub's cache scoping rule (tag refs read only the default branch's caches) and seeing `rust-cache` miss on every tag. His tweet reply: "Your Rust cache was never used".
- Proof in the body: none measured; "This should bring them to roughly 3-4 minutes." My check of the Actions history: tag releases took 11-16 min (v0.12.0 to v0.17.0, 2026-11-12 to 11-16) and 6 min on the next two tags (v0.17.1, v0.17.2). So about 2.5x, short of the 3-4 min claim. By December, releases had grown to 9-23 min and then 53-54 min on v0.22.x (Windows build alone 49 min), as the project added work. The cache win doesn't hold a ceiling on its own.
- Review: cubic bot flagged that `test` should `needs: check`; fixed in 3 min. Merged in 7 min.
- Verdict: merged. The site's "15.5 min to ~3-4 min" is the prediction from the body, not a measurement.

### dblock/dylint-spellcheck (Rust, cargo-dylint)

All three opened 2026-11-16 within 14 minutes, after dblock asked in the follow-up thread. Merged 5.5 to 6.5 h later; dblock's only comments were "Thanks for this!" and "Rebase?".

**#33 Upgrade Dylint to 6.4.0**: a latent breakage rather than speed. Dylint 6.2.0 builds its driver by cloning rust-clippy and checking out `master`, which Clippy renamed to `main`; CI passed only because `~/.dylint_drivers` was cached. Next cache miss (a nightly bump or eviction) would fail Test, Lint and Coverage. Proved it locally with the driver cache removed. Found while trying to measure cold runs, most likely. Not on the site.

**#34 Bump actions/checkout to v7 and actions/cache to v6**: Node 20 deprecation chore, each breaking change checked. Not on the site.

**#35 Build the coverage lint library without debug info** (+11 -1)
- Change: in the test support code, build the instrumented lint library with `debug=0` and `opt-level=3`. Explains why `--release` won't work (`cargo-llvm-cov` only reads objects under `debug`).
- Found by: integration tests running 3-5x slower under coverage, because every `cargo dylint` call loads a 60 MB unoptimized library.
- Proof: local warm-cache table: library 60 MB to 14 MB, integration tests 52 s to 22 s, full `cargo llvm-cov` 60 s to 30 s, lines covered unchanged at 2,019/2,088. Flagged that rust-cache keys ignore test code, so CI rebuilds optimized deps until `Cargo.lock` changes (which #33 does).
- Verdict: merged.

### FindMalek/skiffr#296 ci(e2e): run four playwright workers (+1 -1)
- Change: `workers: 1` to `workers: process.env.CI ? 4 : undefined`, leaving `fullyParallel: false` so in-file order holds.
- Found by: job timings of run 43456063820: e2e took 8m05s of 8m53s, 7.5 min in `playwright test` with "Running 159 tests using 1 worker", while every other job finished in about 1m30s. Checked isolation first: per-test Chromium profile in a fresh temp dir, worker-scoped mock servers on port 0.
- Proof: pinned to 4 cores with `taskset`, 1 worker 7m12s, 4 workers 2m32s three times in a row, 156 passed and 3 skipped every time.
- Staging: daniellockyer/skiffr#1 "skip playwright apt install" opened and closed in 3 minutes after the merge, "Test run on the fork for #295. Not for merging here." A follow-up idea that never went upstream.
- Review: none; merged in 4.5 h.
- Verdict: merged. The headline case of the whole campaign: 1 line, 65% of CI wall time, and the tweet that got 250 likes. Wall time only: he confirmed in replies the runner already had 4 cores, so the bill didn't change much.

### opencoredev (Leo, `leoisadev1`): body template with "Merge Danger"

These four bodies use Summary / Evidence / Merge Danger (Door: two-way, Blast radius). That section isn't in his other repos, so it's probably opencoredev's house style or Leo's request. Each body also says what wasn't checked ("Not checked: the hosted CI run on this pull request").

**sandbox-sdk#58 ci: run CI once per commit and cancel superseded runs** (+9 -0), MERGED
- Change: `push` only on `main`; a concurrency group per PR with `cancel-in-progress`; each `main` run gets a unique `ci-run-<run_id>` group.
- Found by: `gh run list -w CI -L 100`: 52 pull_request and 48 push runs, 31 head SHAs ran under both events.
- Review: Devin and Greptile both flagged in under 3 minutes that a shared `main` group would let a newer push replace a pending one, so some `main` commits would go untested. He fixed it within 2 minutes of each and the per-run-id group is in the final diff. The body names the behavior changes (branches without PRs no longer get CI, conflicted PRs get none). Merged 2026-11-18 by leoisadev1.
- Verdict: merged. Not on the site (it saves billed minutes, not wall time).

**email-sdk#332 ci: build the docs site once in release:ci** (+1 -1), CLOSED
- Change: `turbo build --filter='!fumadocs'` because `docs:check` already built fumadocs and turbo caching is off for it, so `release:ci` built the docs twice (51 s then 45 s, by timestamps).
- Closed 2026-11-25: "superseded: #350 moved the docs site to Blume and rewrote release:ci". The repo moved under the change. Nothing wrong with the PR; it sat 9 days unmerged in a fast-moving repo.

**email-sdk#333 ci: update actions/checkout to v7** (+6 -6), CLOSED
- Closed 2026-11-25: "Superseded by #359, which landed this change on current main with you as co-author." Effectively accepted, re-landed by the maintainer after drift.

**social-sdk#166 ci: stop running the Node tests twice in offline verification** (+0 -1), OPEN
- Change: deletes a `bun run test:node` step that `release:ci` already runs on the same Node version (4,295 tests both times, 16.7 s). Traced since which commit the gate ran it (dfb0234). Still open after a month with only bot reviews.

### ClickHouse/ClickStack#1505 chore: drop npx prefix from concurrently commands (2025-12-19, +4 -4)
- A year older than the rest. Dropping `npx` saves about 80 MB of RAM per process in dev and the all-in-one Docker image, since yarn and the image PATH already resolve `concurrently`. Found "whilst playing around with the all-in-one image". Proof: "tested this locally"; the 80 MB figure carries no measurement in the body. Approved by pulpdrew in 9.5 h.
- Useful as a contrast: his body style a year earlier was 4 bullets and an emoji. The Nov-Dec 2026 bodies are much more evidence-heavy.

### ipinfo/mmdbctl#56-#59 (Go, robustness, 2026-10-29)
- Fuzzing-found bugs, each with a fuzz target and the crashing seed checked in: unchecked type assertions on JSON import rows (#56), short `Read` on size prefixes, fixed with `io.ReadFull` (#57), unbounded pointer recursion causing a fatal stack overflow from the 2-byte input `"\xe1 \x00"`, bounded at 512 to match upstream maxminddb (#58), and an ~800 MB preallocation from a claimed map count, capped at 1024 (#59).
- Bodies are 2-4 sentences, no headings. All merged by silvanocerza on 2026-11-03 (5 days). On #58 the maintainer extended the fix for more memory-exhaustion cases. Not on the site (no speed claim).

### lockyer-labs/runnersbench #59, #63, #69, #70, #71 (his own project)
- A benchmark of CI runner providers (GitHub, Blacksmith, Buildkite, Depot, Namespace, WarpBuild, Ubicloud, Checklane, and more), published as a site and tweeted as heatmaps. These PRs add Buildkite Docker builds, partial re-runs of chosen benchmarks, and real-workload benchmarks: PostHog lint (ruff plus oxlint over about 78k files), PostHog `ty check`, Zod's 8,323-test suite.
- Self-merged within seconds. Footer shows the repo runs Blacksmith's codesmith bot. Same body discipline as his upstream work: pinned versions, fixed commits, what is timed and what isn't, a linked test run with per-runner numbers.
- Why it matters for the cluster: it's the instrument. It tells him what hosted runners cost per core-second and how slow GitHub's disk is, which is where the `taskset -c 0-3` habit (simulate a 4-vCPU `ubuntu-latest`) and the github-actions-hacks product come from. Vendors DM him about their weak cells, per his own tweets.

### Own-fork staging PRs
- **daniellockyer/composer-installer#1, #2**: fork CI experiments for #307 and #309, closed the moment the upstream PR opened, each with a pointer.
- **daniellockyer/skiffr#1**: fork test run for a follow-up (skip Playwright apt install); never went upstream.
- **daniellockyer/orbit#1** (coollabsio/orbit, Coolify's author): every push compiled the Rust server from scratch in the image build (28 min amd64, 21 min arm64) because the git SHA went into both the web bundle and the server via `option_env!`. Fix: hash the web bundle instead of the SHA, move CLI and runtime into the library so the binary only embeds `dist` (binary compile about 13 s), reorder the Dockerfile. Local table: no-change builds 3 s, web-only about 1.5 min plus 13 s. Andras Bacsai cherry-picked both commits to main with Daniel as author the same day. So a fork PR can serve as the submission when the upstream doesn't take PRs, or the owner prefers to land things himself.
- **daniellockyer/nurb#1-#3** (Shpigford/nurb): boot the iOS simulator during `build-for-testing` (the job spent about 5.5 of 7 min waiting on a cold simulator, 335 s inside Xcode's test op), cache the built workbench page across 14 engine shards (15-30 s Linux, 30-85 s Windows per shard), and an experiment that measures and caches simulator first boot. All open on the fork as of 2026-12-19; no upstream PR yet.
- **daniellockyer/framework#1**: Laravel experiment against v13.42.0; notes upstream 13.x already caches it. Scope section and "treat this as directional evidence" about overlapping ranges. A fork PR that documents why it won't go upstream.

## Catalog of reusable CI speedup moves (as sweeps)

Each sweep: trigger, move, and the check he ran.

1. **Lint once in its own job, not per matrix cell.** Trigger: a lint/format/typecheck step inside an OS x version matrix. Move: one job on the minimum supported version, parallel to tests. Check: inject a violation, confirm every plugin fires; diff the effective ignore list (Medusa #12433, where `extend-ignore` vs `ignore` dropped E226).
2. **Use the cores the runner already has.** Trigger: "using 1 worker", serial `execFileSync` loops, single-threaded pytest/PHPUnit on a 4-vCPU runner. Move: Playwright `workers`, `pytest -n auto`, ParaTest, `availableParallelism()` pools. Check: per-worker temp dirs, results collected in input order, N repeated green runs (skiffr #296, Medusa #12434, get-based #1745, composer #309).
3. **Cheaper coverage tracer.** Trigger: test time doubles with `--cov`. Move: `COVERAGE_CORE=sysmon` on 3.12+, empty on older. Check: identical line rate (Medusa #12436). Rust variant: build the instrumented artifact with `debug=0, opt-level=3` where llvm-cov allows (dylint #35).
4. **Skip sleeps in replayed fixtures.** Trigger: slowest tests are exactly the rate-limit sleep length. Move: patch `time.sleep` only in replay mode. Check: recording mode still sleeps (Medusa #12435).
5. **Prefilter before an expensive parse.** Trigger: a transform hook dominating a profiler report while matching few files. Move: a text check the spec guarantees is sound. Check: byte-identical build output plus edge-case tests (get-based #1744, ontos #1749).
6. **Seed the cache where the consumer can read it.** Trigger: tag or release runs always cold. Move: save caches from default-branch runs, restore on tags (leaf #42). Related: share one package-manager cache across tests that each get a fresh home dir (composer #307).
7. **Don't run the same work twice.** Triggers: `push` plus `pull_request` on every branch (sandbox-sdk #58, with per-PR concurrency and unique groups for main), a step that duplicates what a gate script already runs (social-sdk #166), a docs build repeated by `turbo build` (email-sdk #332).
8. **Move compile off the slow runner.** Trigger: a legacy Intel macOS (or other slow) cell dominated by compile. Move: cross-compile on a fast runner, ship a `nextest archive`, shard the test run (lumen #44).
9. **Overlap independent phases.** Tests beside builds after a quick gate (leaf #42); simulator boot during build (nurb #1); model build forked beside analyzers (ontos, maintainer's commit).
10. **Call the tool directly.** `pytest` over `setup.py test`, `flake8` over `pytest --flake8` (Medusa #12433, #12437); `concurrently` over `npx concurrently` (ClickStack #1505).
11. **Fix the hang before parallelizing.** Read both pipes or use files; add a `timeout-minutes` ceiling above the slowest normal job (composer #308).
12. **Keep the build cache keyed on content, not the commit.** Trigger: git SHA baked into an artifact via `option_env!` or a build define. Move: content-hash the bundle (orbit).
13. **Housekeeping that rides along:** Node 24 action bumps with each breaking change checked against actual usage (leaf #41, dylint #34, email-sdk #333), and toolchain pins that only pass because of a warm cache (dylint #33).

## How he finds them

- Start from one recent run of the slowest workflow and read per-step durations and timestamps. Every body links that run. He told people on 2026-11-02 to have an agent turn an Actions run into a Perfetto `.pftrace` to see the job timeline.
- Find the critical path: the job everything waits on (`prepare` in get-based, e2e in skiffr, macOS Intel in lumen, Windows in composer-installer).
- Inside the slow step, look for the tell: "using 1 worker", the same test count printed twice, a step duplicated across 15 cells, the two slowest tests being exactly 5 s, a cache restore that never hits, a profiler line at 86-97%.
- `gh run list -L 100` for workflow-level waste (double triggers).
- Reproduce locally pinned with `taskset -c 0-3` to mimic the 4-vCPU runner, then confirm on hosted CI.

## Body template (Nov-Dec 2026)

Follows the repo's template when it has one (Medusa checkboxes, composer-installer's Proposed Changes / Related Issues / Suggested changelog entry, opencoredev's Merge Danger). Otherwise:

1. One paragraph: the current behavior and its cost in seconds, with a link to the run it came from.
2. Why it happens, at the mechanism level (cache scoping rule, pipe buffer, `extend-ignore` semantics, `import.meta` escape rule).
3. The change, in one sentence or a short diff block, and why it's safe (isolation, output equivalence, version fallbacks).
4. A before/after table. Local A/B pinned to runner core count plus a hosted CI run, ideally a same-day control. Counts of tests passed and coverage unchanged.
5. Negative results and limits stated plainly: "within normal run-to-run variation", "sharding helps less than moving the compile", "Not checked: the hosted CI run on this pull request", "I tried removing the pin, but...".
6. The next win named but left out ("That's a separate fix", "could be a follow-up").

Titles: the repo's prefix form (`ci:`, `test(providers):`, `GH Actions:`, `perf(scope):`) or a plain imperative sentence that names the mechanism, never the speedup. Exception: ontos's title carries the number ("~3m30s to ~50s"), set after the maintainer reshaped the PR.

## Splitting strategy

- One mechanism per PR, opened in a burst (Medusa 5 in 27 min, dylint 3 in 14 min, opencoredev 4 in 26 min, get-based 2 in the same minute).
- Stack when there's a dependency and say so ("Stacked on #41", "Builds on #308"), and rebase on request without fuss ("rebased this PR on the other changes!").
- Put the low-risk piece first so the risky one inherits trust: composer #307 (cache) and #308 (deadlock) merged; #309 (new tool) stalled. Chores (action bumps) go in their own PRs so the speed PR's diff stays about speed.
- Siblings from the same base double as controls for each other's CI timing (get-based).

## Reputation and sponsorship mechanics

- A public, open-ended offer on X, executed within hours, then the result posted back as a quote tweet with a screenshot. The skiffr post (250 likes) out-performed the call (76) and recruited more repos.
- ossperf.com catalogs the work with a headline number per PR and sponsor logos underneath. Chores, robustness fixes and billed-minute savings stay off the site; open PRs with big numbers stay on it (composer #309).
- The cluster's repos are indie and agent-heavy (Coderabbit, cubic, Greptile, Devin on most), maintained by people active on X. They merge fast (7 min to 4 days) and say thanks in public. Contrast jrfnl, a long-time human maintainer, who reviewed in depth, asked for commit-message discipline, and pushed back on #309, partly citing GenAI churn.
- runnersbench and `lockyer-labs/github-actions-hacks` / `setup-build-caching` turn the work into a product and vendor relationship (Buildkite and Synteq offered compute in the thread; vendors DM him). He tried his own hack action in ontos and dropped it when the measurement said it didn't help there, which keeps the credibility intact.
- No sponsor owns a repo in this cluster. Supporters listed (OpenAI Codex for OSS, Grok Builders) suggest the agent-assisted throughput is itself part of the pitch; a reply asked whether he's "prompting claude/codex", and the ontos maintainer's commit was co-authored with Claude.

## What didn't work

- composer-installer #309: biggest speedup, stalled on maintainability (tool outside `composer.json`, CI differs from local).
- opencoredev email-sdk #332, #333: superseded by repo churn within 9 days; #333 re-landed by the maintainer with co-author credit. social-sdk #166 open a month with no human reply.
- Persisting the Composer cache across runs (+1% to -3%), github-actions-hacks on ontos (checkout 2.06 s to 2.35 s), 8 ParaTest processes vs 4 (no gain), more lumen shards than needed: all measured and dropped, and the drops are written into the PR bodies.
- First-pass bugs caught in review: Flake8 ignore semantics (Luna), xdist init race (CI plus Luna), concurrency group dropping pending main runs (Devin, Greptile), escaped module specifier (CodeRabbit), job timeout too tight (jrfnl). He fixed each within minutes to hours.
- leaf #42's claimed 3-4 min was really 6 min, and releases drifted to 53 min within a month as the project grew.
