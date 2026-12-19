# Daniel Lockyer: OTel contrib + collector, and the native/runtime projects

Sources: the downloaded `gh pr view` JSON, inline review comments and diffs under `ossperf/prs/`, plus live `gh` lookups on 2026-12-19 (timelines, linked issues, CONTRIBUTING and AGENTS files, competing PRs). Statuses are as of 2026-12-19.

Scoreboard for this cluster (upstream PRs only):

| Status | PRs |
|---|---|
| Merged (8) | contrib 3939, 3940, 3941, 3973, 3974, 3998; collector 16510, 16512 |
| Closed unmerged (3) | contrib 3938 (self-closed, split up), node 66637 (self-closed after an unanswered review question), playwright 44859 (closed by maintainer in 47 minutes) |
| Open (9) | contrib 3997, 4004, 4007; node 68248 (approved, `author ready`); amaro 543 (changes requested); lz4 2311; llvm 251998 (changes requested), 251999; zlib-ng 2599 (opened today) |

Fork-only (never went upstream): hono 1, undici 1, moby 1 and 2, zstd 1, playwright 2 to 4, amaro fork 1, node fork 1 (`node:otel`).

Timeline: collector PRs on 2026-11-26, the first contrib batch on 11-27 (Claude Opus 5.5 era), a second contrib batch on 12-07, then 12-12 onward a third wave written with Gemini 4 Neon in OpenCode (contrib 3997/4004/4007, node 68248, amaro, LLVM, lz4, zlib-ng, zstd, moby, playwright, undici, hono). The body style, benchmark method, and hit rate all shift between these waves, which is the most useful thing in this cluster.

---

## 1. OpenTelemetry JS contrib

Context: every contrib PR says `Refs open-telemetry/opentelemetry-js#6100`, a tracking issue titled "Performance improvements" opened by maintainer maryliag on 2025-11-12. That's an invitation: a maintainer publicly asked for perf work, so a perf PR here lands in a queue that wants it. He also follows the repo template exactly ("Which problem is this PR solving?" / "Short description of the changes" / Checklist) and, from 3939 on, adds an "AI disclosure" section plus an `Assisted-by` commit trailer citing the OTel GenAI policy.

### contrib#3938 (CLOSED, self) perf(instrumentation-express): run layers with context.with() and avoid per-call allocations

- **Change:** four micro-optimizations in the Express layer patch, +28/-15: replace `context.bind(ctx, fn).apply(...)` with `context.with()`; stop computing `getConstructedRoute()` twice (new optional parameter on `getActualMatchedRoute`); find the `next` callback with a loop instead of `Array.from(arguments).findIndex`; compare the error value directly instead of building an array for `includes`.
- **Found by:** profiling plus reading the patch. The body opens with a cost breakdown: uninstrumented app 208k instructions/request, HTTP instrumentation +190k, Express instrumentation +570k more. That's someone who measured the whole stack first and then went to the biggest line item.
- **Proof:** the strongest method in the cluster. Express 5.2.1 app, 8 spans/request, `BatchSpanProcessor` with a no-op exporter, app pinned with `taskset`, fixed 2,000 req/s from `autocannon` on other cores, `perf stat` instructions over a 9 s window after warm-up divided by requests served. CJS and ESM (through `hook.mjs`) both measured. Before/after alternated over 3 rounds, medians, and the ranges are reported as separated (CJS 963k to 997k before vs 847k to 854k after). Result: 994k to 853k instructions/request (-14%) CJS, 903k to 787k (-13%) ESM. It even explains why there's no throughput number ("Since the request rate is fixed, the gain shows up as CPU per request").
- **Review:** none. Zero human reviews in 10 days. No AI disclosure in body or commit (the only 11-27 PR without one).
- **Close:** Daniel closed it himself on 2026-12-07 13:03. Earlier that morning he had staged two single-change replacements on his fork (fork #1 `Array.from` at 07:44, fork #2 `context.with` at 09:37) and the strict-mode fix (fork #3 at 10:20). Upstream 3973 opened 09:29 and 3974 at 13:04, one minute after the close. 3998 followed on 12-12.
- **Lesson:** the bundle sat untouched; the split pieces merged in 6 days (3973) and 18 hours (3998). Four equivalence arguments in one diff means a reviewer must verify four things before clicking approve; one change per PR means one argument. The route-dedupe and error-check pieces were dropped entirely in the split, probably because they couldn't show a profile line of their own. What carried over was the profile evidence, now attached per change ("that one line was ... about 4.7% of all server CPU").

### contrib#3939 (MERGED, 12 days) perf(winston-transport): avoid copying the record in emitLogRecord

- **Change:** +25/-17 in `utils.ts`. Replace two object-rest destructurings per log line (`const { message, level, ...splat } = record;` then another rest to strip the event name) with one `Object.keys(record)` loop that skips the excluded keys. Also: create the `ancestors` `Set` in `normalizeAttributeValue` only for objects (it was a default parameter, so evaluated on every call), use `Array#includes` instead of a per-record `Set` for one excluded key, and plain assignments instead of spreading temporary objects.
- **Found by:** CPU profile ("Those two lines were about two thirds of the function's own CPU time in a profile"), then reading for allocations. The default-parameter `Set` is a pattern-grep kind of find.
- **Proof:** same harness style as 3938. Winston 3.3.3, 200,000 lines with 4 metadata fields inside an active span, JSON format to a no-op stream, `WinstonInstrumentation` with log sending to a `LoggerProvider` + no-op exporter. `perf stat` 3 repeats per build, an `N=0` run subtracted to remove startup, alternated 3 rounds, medians. 71.7k to 62.1k instructions/line (-13%) CJS, 69.4k to 60.8k (-12%) ESM, ranges separated. Then the key move: context lines. Without OTel the app costs 28.8k/line; with correlation only, 40.7k; so log sending adds about 31.0k, "and this change removes about 30% of that." That turns a 13% headline into a statement about the component's own overhead.
- **Equivalence argument** is explicit: rest destructuring followed by `for...in` with `hasOwnProperty` visits the same own enumerable string keys in the same order as `Object.keys`. Tests: 33 + 36 pass unchanged.
- **Review:** pichlermarc approved and merged same minute, "thanks!", 12 days after open. No questions.
- **Verdict:** merged because it's local, the equivalence is argued in one sentence, and the benchmark quantifies the overhead the maintainers care about (instrumentation cost on top of the app).

### contrib#3940 (MERGED, 16 days) perf(instrumentation-pino): don't convert log lines to Buffers in the log-sending stream

- **Change:** +3/-1. Construct `OTelPinoStream` with `{ decodeStrings: false }`, so `_write` gets pino's JSON string instead of a Buffer that `JSON.parse` converts back to a string.
- **Found by:** reading Node's `Writable` defaults against the call path; probably surfaced in the same pino profile.
- **Proof:** same harness (pino 8.21.0, 300,000 lines). 60.5k to 56.4k instructions/line (-7%) CJS, 58.2k to 54.4k ESM, ranges separated; "removes about 11% of" the 35.9k that log sending adds. Safety argument: the stream is internal and its only writer writes strings.
- **Review:** Copilot reviewer "approval recommended"; maryliag approved and merged.
- **Verdict:** the smallest diff in the cluster, merged without discussion. A three-line change with a measured 7% is an easy yes.

### contrib#3941 (MERGED, approved day 4, merged day 12) perf(instrumentation-graphql): use named imports from @opentelemetry/api

- **Change:** +44/-52. Replace `import * as api from '@opentelemetry/api'` with named imports and `import type`, so the CJS bundle reads `context`/`trace` directly instead of through the `__toESM` interop object whose properties are getters calling bound functions.
- **Found by:** reading compiled CJS output, then porting a fix he'd already landed in the core repo ("the same issue open-telemetry/opentelemetry-js#7355 and #7402 fixed in sdk-trace and sdk-logs"). This is pattern transfer: find a mechanism once, grep every package for it. Also refs the long-standing #1739 (GraphQL span-per-field cost).
- **Proof:** graphql 16.12.0, 5,000 queries returning 20 users (165 spans/query). Instructions and cycles, 3 repeats, N=0 subtracted. CJS 10.80M to 9.76M instructions (-10%), cycles -7%. ESM: "no change", ranges overlapped, and he says why it isn't expected to change (ESM doesn't use the interop helper). Reporting the null column honestly is what makes the CJS column credible. Context: 2.42M per query without the GraphQL instrumentation; `ignoreTrivialResolveSpans: true` drops to 5 spans, so he points at the real cost driver without overclaiming.
- **Review:** pichlermarc approved 12-01, merged 12-09. No comments.

### contrib#3973 (MERGED, 6 days) perf(instrumentation-express): find the layer callback without copying arguments

- **Change:** +8/-3. A `for` loop over `arguments` to find the callback index, capturing the original callback before replacement. One piece of 3938.
- **Found by:** CPU profile: "that one line was the largest self-time hotspot in the instrumentation: about 4.7% of all server CPU, more than @opentelemetry/sdk-trace's own self time." Plus a micro-measurement: `Array.from` costs 850 to 900 ns per call via V8's iterator path, the loop about 40 ns.
- **Proof:** method changed from 3938. Now wall clock: Express 5.2.1, 9 routes covering many middleware shapes, load from a separate process over 32 keep-alive connections, five alternated 8-second runs. 5,080 to 5,910 req/s, 220 to 188 us CPU/request. "Faster in all five pairs. The machine is noisy, so treat the size of the gain as approximate." Profile: the handler's self time fell from about 1,055 ms to 360 ms over 15 s.
- **Review:** maksimgm (contributor) approved with a useful note that his own #3990 adds the same `Array.from` + `findIndex` and he'd switch to this loop. Copilot "approval recommended". maryliag merged.
- **Note:** no AI disclosure and no `Assisted-by` trailer, unlike 3939 to 3941 and 3998. The body is shorter and more personal ("I alternated").

### contrib#3974 (MERGED, 2 days) fix(build): emit "use strict" in CommonJS output

- **Change:** +3/-0 in the shared `tsdown.config.ts`: `outputOptions: { strict: true }`.
- **Found by:** a side effect of the `arguments` work. In sloppy mode `arguments` stays aliased to named parameters, which makes the loop in 3973 slower (61 ns sloppy vs 10 ns strict). He traced it to the `tsc` to `tsdown` migration (#3766): Rolldown's `output.strict: 'auto'` keeps only source directives, TS sources have none, so all 419 `.cjs` files in 74 packages lost `"use strict"`.
- **Framing:** filed as `fix(build)` and argued as correctness first: CJS users run different semantics from tests and ESM users (`this` is `globalThis`, frozen-property writes fail silently). "This is a correctness fix more than a performance one."
- **Proof:** rebuilt all 74 packages; all 419 `.cjs` start with the directive, no `.mjs` does, output otherwise identical; every CJS entry `require()`s; `nx run-many -t test` passes except one named timing-dependent AWS test he reran 3/3. Benchmark: "+2.0% requests per second on main".
- **Fork vs upstream:** fork #3 carried the honest version: "+2.0% ... (95% CI -4.8% to +9.3%) ... Neither result is distinguishable from noise end to end." The upstream body dropped the CI and the noise sentence. The upstream text reads stronger than the data; nobody objected because the PR was merged on its correctness argument, but this is the one place the trim made a claim less accurate.
- **Review:** raphael-theriault-swi and pichlermarc approved; merged in 2 days, the fastest non-trivial contrib merge.
- **Lesson:** a regression with a named lineage commit and a semantics argument merges faster than any perf claim.

### contrib#3998 (MERGED, 18 hours) perf(instrumentation-express): run layer handlers with context.with instead of context.bind

- **Change:** +6/-2. `context.with(ctx, () => fn.apply(this, arguments))` in two places. The other piece of 3938.
- **Found by:** CPU profile: `_bindFunction` and callees 4.0% of busy CPU, context manager plus `defineProperty` 5.0%. He names the mechanism (`bind` allocates a wrapper and calls `Object.defineProperty(wrapper, 'length', ...)` under `AsyncLocalStorageContextManager`).
- **Proof:** the best wall-clock method in the cluster. 10 rounds of 10 s, variants in shuffled order per round, server pinned to two cores, client to a third, gains paired within each round, with 95% CIs: +13.4% (+6.8% to +20.4%), faster 10/10; with #3973 also applied, +20.6% (+13.1% to +28.6%). Profile after: `_bindFunction` gone, context manager self time 0.4%. He includes a failed alternative: `context.with(ctx, fn, this, ...arguments)` was about as slow as `bind` because spreading `arguments` uses the iterator protocol. And a scope limit: "This app has about 5.7 spans per request and handlers that do almost nothing ... Apps whose handlers do real work will see a smaller relative gain."
- **Review:** david-luna approved in 3.5 hours, maryliag merged next day.
- **Fork note:** staged as fork #2 on 12-07 but held until 12-12, i.e. he waited while 3973 was in the queue rather than stacking two Express PRs at once. The body says "independent of #3973 ... The two branches merge cleanly."

### contrib#3997 (OPEN) perf(instrumentation-pino): optimize otelMixin hot path

- **Change:** +74/-18 (50 of it tests). Fast-path `traceFlags` 0/1 to `'00'`/`'01'`, a literal object when `logKeys` isn't configured, one `getConfig()` read per call, skip `_callHook()` when `logHook` is unset.
- **Found by:** Gemini-assisted profiling of the pino mixin.
- **Proof:** weaker method. An in-process interleaved microbenchmark (7 rounds of 200,000 `otelMixin` calls): 3.85M to 5.16M ops/s (+34.1%). No machine, no end-to-end number, no "what fraction of a log line is this". "Verification" lists the commands he ran.
- **Review:** only Copilot, which asked for tests of flags 0, 1 and a fallback (2) under default and custom keys. He added exactly that test as a second commit the same morning (fork #4 shows the same commit). No human review in a week.
- **Read:** three changes in one PR again, measured on a microbenchmark, in a package where he already has a merged PR. The bundle pattern from 3938 returned.

### contrib#4004 (OPEN) perf(instrumentation-undici): optimize URL and query string redaction

- **Change:** +117/-43. `Set` lookup for sensitive keys, a `decodeQueryKey` fast path when no `+` or `%`, an `indexOf`-based scanner replacing `split('&').map`, a guard before the authority regex, and a single redaction pass using the parsed `URL` instead of calling both `redactUrl` and `redactQueryString`. Adds a credential-plus-fragment test.
- **Proof:** in-process interleaved microbench, 7 rounds: lifecycle +27.7% / +29.9% / +1.0% (no query), `redactQueryString` 1.99x and 2.37x.
- **Review:** Copilot found a real bug: for `'flag&'.repeat(n)`, `indexOf('=', pos)` scanned the whole remaining query for every key, making redaction quadratic. He force-pushed a fix on 12-16 (caches `nextEq` and only rescans when it falls behind `pos`). No human review.
- **Read:** a hand-written scanner replacing `split` is where quadratic regressions hide. A bigger rewrite drew a correctness finding the small PRs never did.

### contrib#4007 (OPEN) perf(instrumentation-undici): avoid per-request allocations and use performance.now()

- **Change:** +169/-86. A `getUserAgentHeader` scanner instead of building a `Map` of all headers, `performance.now()` instead of three `hrTime` tuples (citing his own opentelemetry-js#7470), hoisted constants, hook guards, and moving `@opentelemetry/core` to devDependencies.
- **Proof:** microbench, +9.9% to +27.4% on three lifecycle cases.
- **Review:** Copilot found a regression: `Number(requestUrl.port)` plus a truthiness check dropped explicit port `0` from spans and metrics. Fixed by force-push 12-17 (`typeof serverPort === 'number'`). No human review.
- **Read:** six kinds of change in one PR, including a dependency move. Every one is defensible, but the reviewer must check six equivalences, and the bot already found one that wasn't.

### Fork twins for contrib

- fork #1 = 3973 (fork still open, never cleaned up). Identical body.
- fork #2 = 3998. Identical body; held 5 days.
- fork #3 = 3974. Fork body had the 95% CIs and "not distinguishable from noise"; upstream dropped them.
- fork #4 = 3997. Fork used a generic "## Summary / ## Benchmark Results / ## Verification" layout; upstream was rewritten into the repo's template headings. Fork closed 12-13 after the upstream was opened.

The fork step looks like a dress rehearsal: open the PR against his own fork to see the rendered diff and body, then re-file into the upstream template.

---

## 2. OpenTelemetry Collector (Go)

### collector#16510 (MERGED, 3.5 hours) [pdata] Fix failing GetOrPutEmpty and profiles JSON benchmarks

- **Change:** +2/-2 in two test files. `BenchmarkMapGetOrPutExisting` looked up zero-padded `attribute.007` while #16321's helper inserts `attribute.7`, so sizes 1, 8, 32 failed (128 passed only because both forms are `attribute.127`). `BenchmarkProfilesMarshalJSON` used a fixture that sets both `Key` and `KeyStrindex`, which #16016 made illegal; switched to the existing `generateProfiles(b, 1, 1, 1, 100)` helper.
- **Found by:** running the benchmark suite before optimizing anything. "Neither failure shows up in CI because CI doesn't run benchmarks."
- **Proof:** none needed beyond the cause analysis, which names both lineage PRs.
- **Review:** dmathieu approved in 8 minutes, mx-psi merged. `Skip Changelog` label.
- **Body:** collector template, terse bullets, and the template's "I, a human, wrote this pull request description myself" box checked. The collector's AGENTS.md says agents must not check that box; the prose here is noticeably plainer than his JS bodies, consistent with a hand-written description.

### collector#16512 (MERGED, 8 days) [chore] [exporterhelper] Compute byte limit once in splitting benchmarks

- **Change:** +12/-6. Six byte-size splitting benchmarks computed a constant limit inside the timed loop by sizing a freshly generated 10,000+ item payload on every `MergeSplit` call; moved before the loop.
- **Proof:** `benchstat`, 6 runs each, the Go idiom. `ManySmallProfiles` 7.63 s / 4.04 GiB / 110M allocs to 20.5 ms / 7.7 MiB / 173k allocs; `ManySmallLogs` 5.39 s to 6.0 ms. `make lint` and package tests pass.
- **Review:** jkoronaAtCisco asked for a `[chore]` prefix or `skip-changelog` label; he renamed the title that evening. Four approvals; codeboten merged on 12-04.
- **Read:** both collector PRs fix the measuring instrument, not the product. They're cheap trust: small, obviously correct, and they make every later perf claim in those packages checkable. It's also how he learned that the benchmark harness was broken before claiming any speedup with it.

---

## 3. Node.js core

### node#66637 (CLOSED, self, after 38 days) fs: fix do_not_throw_error argument index in sync fstat

- **Change:** +43/-4. C++: read `do_not_throw_error` from `args[3]` instead of `args[2]` (always undefined on the sync branch). JS: `tryStatSync` now passes `false` for the flag and wraps the call in `try/finally` to close the fd it owns before rethrowing. New test exercises the binding through `internalBinding`.
- **Found by:** reading the binding against its comment (`// fstat(fd, use_bigint, undefined, do_not_throw_error)`); a bug, not a perf change. "Assisted-by: MiniMax M3.1 Flash Preview + Opus 5.5" in the body. Refs #49868, which introduced the flag.
- **Review:** addaleax, on 10-30 (20 days in): "Can you explain why we're switching `shouldNotThrow` from `true` to `false` and adding `try`/`catch`? The C++ fix seems unambiguously correct, but the motivation for the corresponding JS changes isn't really explained anywhere."
- **What happened:** he never replied. He closed it and deleted the branch on 11-17. On 12-08 IlyasShabi opened node#68095, "fs: remove never used throw flag in sync fstat": same JS `try/finally` change, but deleting the flag from the binding and from `fstatSync` instead of fixing its index. jasnell and Ethan-Arrowood approved; landed 12-10, two days.
- **Lesson:** his PR was internally inconsistent. It fixed a flag and then stopped the only caller from using it, so the C++ fix became dead code, which is exactly what addaleax's question was circling. The winning PR made the same observation and subtracted: if no caller needs the behavior, delete it. Second lesson: a reviewer question in Node core is a gate; silence reads as "author can't explain the change," which is the bar in Node's AI policy.

### node#68248 (OPEN, approved twice, `author ready`) zlib: reuse native handles in sync convenience calls

- **Change:** +45/-7 in `lib/zlib.js`, +59 tests. `zlibBufferSyncWithDefaults()` cached one resettable `{ handle, writeState }` per mode and calls `handle.reset()` (`deflateReset`, `inflateReset`, `ZSTD_CCtx_reset`, `ZSTD_DCtx_reset`) instead of creating and closing a native handle and its codec tables on every `deflateSync(buf)`. Errors discard the handle; re-entrant calls (async_hooks) allocate their own; Brotli excluded because its `ResetStream()` recreates C state; zstd reuse capped at 256 KiB.
- **Found by:** building on a maintainer's recent change. He cites `0160710ceb2` (#66864, anonrig, merged 10-28: "skip the stream in sync convenience calls without options"). After that change removed the stream, the handle init/close became the dominant cost, so this is the next step down the same path.
- **Proof:** Node's official `benchmark/compare.js`, 10 runs, `n=400000`, `inputLen=1024`: `deflateSync` 65k to 146k ops/s (2.23x), `inflateSync` 273k to 1.15M (4.21x). All nine sync methods listed (+73% to +335%). Tests: zlib and async-hooks suites. Scope reasoning for the zstd cap is precise and sourced: 256 KiB matches zstd's `<= 256 KB` parameter tier in `deps/zstd/lib/compress/clevels.h`, above which `windowLog` jumps 18 to 21, so cached zstd memory stays comparable to zlib's ~256 KiB deflate state. The fork version only said "so a one-off large frame cannot retain large window buffers"; the upstream body upgraded it to a file-and-constant citation. AI disclosure section plus `Assisted-by: OpenCode (Gemini 4 Neon)` and DCO sign-off.
- **Review:** jasnell approved 7 hours after open, again after a push; gurgunday "lgtm" on 12-19. Jenkins CI flaked twice; Daniel asked "Safe to say flaky CI? I can't see Jenkins" and MikeMcC399 confirmed after two reruns. Awaiting landing.
- **Verdict:** on track. It uses the project's own benchmark tool, sits on a lineage commit a collaborator wrote, and pre-answers the obvious memory-retention objection with a source-cited cap.

### Node fork-only: daniellockyer/node#1 "otel: add experimental node:otel tracing SDK" (+3,893)

- **What it is:** a whole built-in OpenTelemetry tracing SDK behind `--experimental-otel`: OTLP/HTTP JSON exporter, batch processor, samplers, W3C propagation, http/https/fetch auto-instrumentation over diagnostics channels, 606 lines of docs, 8 test files, benchmarks, and one change outside the module (`http: run request listeners within request.start stores`). Overhead table: hello-world 39k req/s untraced, 28k traced; 490k spans/s.
- **Why not upstream (my read):** a Node collaborator, bengl, already has nodejs/node#66587 "lib: add built-in OpenTelemetry tracing" open (+3,236, opened 10-08, last updated 2026-11-25 14:30); an earlier attempt (#61907) closed after 24 comments. Daniel's fork PR was created the same day, 3.5 hours after that update. Upstreaming a competing 3,900-line built-in module against a collaborator's open PR would be the wrong move; the fork reads as a study prototype (to understand where OTel JS overhead lives, which feeds his contrib/SDK perf work) or material to offer on #66587. The one generally useful commit (request listeners running inside `request.start` stores) is the piece most likely to go upstream on its own.

### Node fork #2 = node#68248

Same change; fork closed after the upstream opened. Diffs from fork to upstream: "previously created" became "currently creates"; the nine-method table became a compact bullet list; the zstd cap gained the `clevels.h` citation; an "AI Disclosure" section was added; the "Testing" section was dropped from the body (left to the commit and CI).

---

## 4. amaro (Node's TypeScript stripper, Rust to WASM)

### amaro#543 (OPEN, changes requested) perf: skip UTF-16 offset walk in tokenize for ASCII input

- **Change:** +8/-6 in `tokenize.rs`. When `code.is_ascii()`, skip the `SourcePosition::advance_to` pass, since UTF-8 byte offsets equal UTF-16 offsets for ASCII.
- **Proof:** 9 interleaved rounds, median latency, Node 26.13.1: -7.6% to -11.1% across 105 B to 100 KB ASCII, +2.1% "(noise)" on non-ASCII. Token output asserted identical. Tests pass.
- **Review:** kdy1 (SWC author, amaro maintainer) said "I'm verifying the numbers locally", then posted a changes-request drafted by an AI review harness (coordinator plus four reviewer models, labelled as such). The finding: `is_ascii()` scans the whole input, while the old offset walk stopped at the last returned token. A long REPL paste with an early syntax error returns 5 tokens, so the new check reads 100 KB the old code never touched: 154.3 to 162.5 us (+5.3%), IQRs not overlapping, reproduced on macOS arm64. The review also independently reproduced the speedup (-5.6% to -7.3%) with a stricter method: one process per round per variant, pinned core, median of round medians with IQRs, named CPU (i7-13700F), through the WASM build.
- **Read:** the claim "the SourcePosition pass can be skipped completely" was scoped by input encoding but not by how much of the input the function actually consumes. The fix is to check `is_ascii()` only up to the last token's end. The maintainer's benchmark table is better than the PR's: per-row sizes and token counts, IQRs, environment. No reply from Daniel in 5 days.

### amaro fork #1 (closed, never upstream) perf: use Buffer.write in passStringToWasm0

- **What it is:** patches `wasm-bindgen`'s generated JS glue (via `tools/patch-wasm.mjs` regex replacements, failing loudly if the glue changes) to use `Buffer.byteLength` + `Buffer#write` into WASM memory instead of `charCodeAt` loops and `TextEncoder.encodeInto`.
- **Why it didn't go upstream (my read):** its own table is suspect and mixed. `tokenize` 20 KB ASCII 84.44 us to 5.14 us (-93.9%) contradicts the same branch family's tokenize numbers (amaro#543 measures 20 KB tokenize at 3,605 us), so the harness was probably measuring something else. The 95 B case regressed 4.6%. And patching generated glue with string replacement is a maintenance burden a maintainer would push back on. It was closed on 12-18, four days after kdy1's rigorous review of #543 showed the maintainer re-runs every number.

---

## 5. lz4

### lz4#2311 (OPEN, 1 day) lz4, lz4hc: add fast path for inputs < LZ4_minLength in one-shot APIs

- **Change:** +90/-6 (lib +22). In `LZ4_compress_fast()` and `LZ4_compress_HC()`, if `unlikely((U32)srcSize < (U32)LZ4_minLength)` emit one literal token (`srcSize << ML_BITS`) plus the raw bytes, returning 0 when `dstCapacity < srcSize + 1`. The rest of `LZ4_compress_fast` moved into a nested block so declarations stay at the block top (C90).
- **Found by:** reading the one-shot entry points: under 13 bytes no match is possible, yet the functions zeroed a 16,416-byte stack state or allocated 327,784 bytes (HC ext state) first. Exact byte sizes are in the commit message.
- **Claim scoping:** the title and body scope everything to "inputs < LZ4_minLength" and to "one-shot APIs". The behavior change is disclosed precisely: under `LZ4_HEAPMODE=1`, `LZ4HC_HEAPMODE=1` or `LZ4_STATIC_LINKING_ONLY_DISABLE_MEMORY_ALLOCATION`, 0 to 12 B inputs now succeed without allocating instead of failing on `ALLOC`. Output is bit-for-bit identical.
- **Proof:** median of 11 AB/BA rounds pinned to core 2, on two CPUs and compilers: Zen 5 EPYC 9575F with GCC 13.3, Zen 2 EPYC Rome with GCC 15.2. Default 0.056 to 0.0031 us (18 to 19x) and 0.162 to 0.0065 us (25 to 31x); HC L9 1.08 us to 0.0016 us (662 to 674x). Mixed one-shot workloads with 50% / 80% tiny inputs (1.43x to 4.60x), which is the realistic framing. And the control: inputs >= 13 B and `fullbench-compare.sh` flat. Tests: `compress_tinyInputs` and `compress_HC_tinyInputs` sweep n = 0..12 and every capacity 0..bound (and every HC level), cross-checking against the `extState` paths, checking the canary byte after the output, and decompressing. ASan+UBSan, `-Werror` under C90/C99/C11 with `-pedantic -Wc++-compat` and C++98.
- **House rules:** lz4's `AGENTS.md` asks for exactly this: PRs to `dev`, C90 and C++ compatible, changes measured with `fullbench-compare.sh` ("not estimated"), a `TEST()` in `tests/unit/unittest_<file>.c`, and a `NEWS` line in the same PR "short, in the style of previous versions" for large speed changes. He added `perf : LZ4_compress_default(), LZ4_compress_fast() and LZ4_compress_HC() : inputs under 13 bytes skip state initialization (up to 18-30x and 660-1500x faster)` right under a peer's similar line. AI disclosure as an italic footer.
- **Fork twin:** daniellockyer/lz4#1 shows +1,277/-179 across 21 commits, but 20 of those commits are upstream `dev` work by Cyan4973, phenomenon0 and arshsmith1 (his fork's base was stale). Only the last commit is his. The upstream body changed "238/238 passed" to "252/252 passed after rebasing onto dev dbf3c31" and rounded the state sizes. Fork closed with "Moved to upstream PR on lz4/lz4."
- **Status:** no review yet (opened 12-18).

---

## 6. LLVM

Both opened 12-13 within 13 minutes, both from one profiling session: `llc -O3 -disable-verify -filetype=obj` on Redis's 20 largest C translation units, x86-64.

### llvm#251998 (OPEN, changes requested) [IR] Cache per-pass dead passes and analysis impls in FPPassManager

- **Change:** +72/-20 in the legacy pass manager. A `LastUserVersion` counter, `findLastUses()` iterated directly instead of copying into a `SmallVector`, a flat per-pass-index `PassCache` caching dead passes and whether analysis impls are initialized.
- **Found by:** `perf` profile: `collectLastUses` 0.71% and `initializeAnalysisImpl` 0.49% of backend time.
- **Proof:** LLVM-native metric: retired instructions 28,598,637,447 to 28,295,577,295 (-1.06%, +-0.04% over 3 runs), profile entries to 0 samples, all 20 `.o` files byte-identical by `sha256sum`, 947 IR unit tests pass.
- **Review:** aengelke, in 87 minutes: "We should finish porting to the new PM instead of enhancing the legacy PM." Changes requested.
- **Lesson:** the evidence was fine; the target was wrong. The legacy PM in codegen is being retired, so speeding it up adds code to something the project is trying to delete. A 10-minute check of the subsystem's direction (recent commits, open RFCs on the new PM port for codegen) would have predicted this.

### llvm#251999 (OPEN, no review) [LiveDebugValues] Optimize register def and regmask clobbering in InstrRefBasedLDV

- **Change:** +61/-58. A `TrackedNonSPRegs` list so regmask clobbering skips spill slots and SP aliases, `defReg` returning `LocIdx`, skipping `DeadRegs` inserts when there is no transfer tracker, dead `RegMasks` vector removed, a duplicate spill query reused.
- **Proof:** retired instructions -2.15% (+-0.07%, 3 runs), per-function profile deltas (e.g. `writeRegMask` 0.58% to 0.00%), byte-identical objects, targeted gtest and lit suites listed.
- **Review:** none in 6 days. LLVM PRs often need the author to ping or request specific reviewers (the debug-info owners); nothing in the thread shows he did.
- **Culture notes for both:** he matched LLVM in several ways: bracketed component tag titles, retired instructions as the metric (the compile-time tracker's own metric), byte-identical output as the correctness proof. He missed two things: no link to llvm-compile-time-tracker or CTMark numbers (LLVM reviewers trust that tracker over a private Redis corpus), and no AI disclosure in body or commit, although LLVM's `AIToolPolicy.md` requires disclosure and says PR descriptions "must be fully human-written". Every other repo in this period got a disclosure section; LLVM's bodies read in the same generated style as the Gemini-wave PRs. If a reviewer notices, that's a policy problem larger than the code.

---

## 7. zlib-ng

### zlib-ng#2599 (OPEN, opened 2026-12-19) deflate_rle: check 4-byte run with overlapping 16-bit compare

- **Change:** +17/-16 in `deflate_rle.c`, +37 test. New `is_run()`: two overlapping 16-bit loads (`zng_memread_2(scan) == zng_memread_2(scan + 1) && scan[0] == scan[3]`) prove four equal bytes before calling `compare256_rle`; targets where `OPTIMAL_CMP == 8` keep byte compares. Previously a 3-byte repeat triggered the 256-byte scan only to produce `match_len == 2`, below `STD_MIN_MATCH`, and emit a literal.
- **Found by:** reading the RLE loop against the format's minimum match. The body explains it in plain words: `Z_RLE` needs the previous byte plus three repeats; for `AAAB` the old code did the work only to emit a literal.
- **Proof:** corpus plus synthetic. Silesia and Calgary files: -1.4% to -18.4% time; `benchmark_zlib` synthetic: -0.5% (striped_rgb) to -41.6% (dna). Setup fully specified: EPYC 9575F, 8 vCPU, Ubuntu 24.04, Linux 6.18.67, GCC 15.2 static Release, `-falign-functions=64 -falign-loops=32` (alignment flags pinned to keep code layout from faking a result), pinned to CPU 0, best of five interleaved rounds, `--benchmark_no_aslr`. Unusual honesty: "Measured before the final if/else cleanup", then a separate check of the cleanup on EPYC Rome (-1.14% to +1.47% vs the previous revision, "no clear performance change"). Byte-identical compressed output in 102 cases; full `gtest_zlib` 3,743 passed. New test covers run lengths around the minimum and maximum and a `Z_SYNC_FLUSH` split.
- **Body shape:** the cleanest of the Gemini wave. Prose first, a bold one-line result, then the tables under a subheading. CodeRabbit gave 5/5 minimal risk and applied the `optimization` label. No AI disclosure in body or commit.
- **Fork twin:** identical body; fork closed two hours after upstream opened.

---

## 8. Playwright

### playwright#44859 (CLOSED by pavelfeldman in 47 minutes) perf(screenshot): batch masks by frame execution context

- **Change:** +53/-4. Resolve all mask locators first, then draw masks once per execution context, instead of re-laying out every earlier mask for each locator. Test added.
- **Proof:** headless Chromium, 640x480, median of 7 after a warm-up, PNG byte-identical; 200 masks 298.5 ms to 32.5 ms (9.19x), Chromium `LayoutCount` 204 to 3. At 1 to 10 masks: no change, reported.
- **Close:** "Please start with filing an issue as per contributors' guide". Playwright's CONTRIBUTING now says every PR needs an issue, a core member assigns the issue to their coding agent, and "If your change looks better than the agent's, we will land your pull request and discard the agent's. Otherwise, we will land the agent's pull request and close yours."
- **What happened next:** he filed three issues on 12-18, each with a gist repro, versions, and a measurement table:
  - #44863 (screenshot masks): the Playwright bot reproduced it (206 layouts for 200 masks), wrote its own fix, and opened draft PR #44878 "fix(screenshot): batch masks by execution context", the same idea and nearly the same title as his. Issue still open.
  - #44885 (chained locators and `filter({ has })` scale quadratically, the issue behind fork #3) and #44884 (assertion previews built under `--trace=off`): both closed by pavelfeldman within hours: "Your example is speculative, fixing it would increase code complexity with no real-world benefit."
- **Lesson:** Playwright has replaced contributor PRs with an issue-to-agent pipeline. The unit of contribution there is the issue with a repro; the code is optional and competes with their bot. And synthetic scale (5,000 sibling articles, 10,000 shadow roots) didn't count as real-world evidence. The masking case survived because "200 masks" is plausible for real visual tests and the repro showed identical PNGs.

### Playwright fork #2 to #4 (open on fork, not upstream)

- #2 perf(selectors): reuse bounding boxes within each layout selector. `button:right-of(label)` with 500+500 elements, 4.1x to 15.2x across three browsers.
- #3 perf(selectors): index query caches by scope. Chained/`filter({has})` over 5,000 articles, 15x to 70.7x. Its issue (#44885) was rejected as speculative, so this one is dead upstream.
- #4 perf(selectors): append CSS matches across shadow roots. 5.7x to 9.2x at 10,000 roots; honestly reports slower cells (plain Firefox 31.91 to 35.51, 100-root Chromium).
- Why parked: Playwright requires an issue per PR, and the maintainer just called this class of scale "speculative". Without a real-world user report, these stay on the fork. Quality-wise they're good: three browsers, ordered-result equivalence checks, small-N controls.

---

## 9. Fork-only, other projects

### zstd fork #1 ldm: compare backwards matches sizeof(size_t) bytes at a time (open on fork, re-pushed 2026-12-19)

- **Change:** +15/-5 in `zstd_ldm.c`. `ZSTD_ldm_countBackwardsMatch()` compares a word at a time and byte-swaps the XOR so the existing `ZSTD_NbCommonBytes()` counts from the end.
- **Proof:** 50 MB archive of six zstd revisions (a realistic `--long` input), +7.3% to +10.3% compression throughput at levels -3 to 9, 12 paired rounds against `dev` `f14ad60`, byte-identical output, one EPYC 9575F core, GCC 13.3. "AI assistance: OpenCode with Astra and Neon."
- **Why not upstream yet (my read):** zstd's CONTRIBUTING says non-trivial optimizations "should be discussed in an issue first", and "a claim of general improvement needs numbers from several configurations: different CPUs, compilers, and data"; they benchmark x86-64 and AArch64 themselves. He has one CPU and one compiler. The commit was reworded today, so it's being polished; expect a second machine (and clang) before it goes up, possibly with an issue first.

### moby fork #1 containerd: reuse manifest data and snapshot usage when listing images (+629/-96) and #2 logger: reuse queue slots for non-blocking log messages (+385/-17)

- **#1:** stops `docker images` from re-reading the same manifests/configs, indexes containers once, shares snapshot lookups. `BenchmarkImageList` with simulated store latency and a no-op snapshotter: 37.55 to 9.33 ms at 10 refs; allocations -34% to -69%. Self-disclosed limit: "Live containerd performance remains unmeasured."
- **#2:** the non-blocking log ring resliced its head, exhausting capacity; replaced with a circular buffer. 57 ns to 33 ns, 22 to 0 B/op. Notes the race detector flagged an unrelated test that also fails on the original code.
- **House style already applied:** both bodies end with moby's required "Created with: OpenCode" note and the optional release-notes block, and say who did what ("Gemini 4 Neon wrote most of the implementation and tests. GPT-6.3 Astra reviewed ... and prepared this description.").
- **Why not upstream yet (my read):** moby's CONTRIBUTING asks to "Discuss significant improvements ... in a GitHub issue before starting implementation." 629 lines through the image-list path is significant, and the headline number comes from a simulated store; a live containerd measurement is the missing piece he names himself. #2 is smaller and closer to ready.

### undici fork #1 perf(core): optimize TernarySearchTree with root dispatch and balanced insertion (closed 12-17)

- 128-slot ASCII root array plus median-first insertion of well-known header names, because alphabetical insertion degenerated the root BST into a 19-node list. Microbench `tree.lookup` 40.2 to 23.3 ns (1.72x). Found by profiling `fetch()`: `TstNode#search` was ~1.64% of process CPU.
- **Why dropped (my read):** the ceiling. If the function is 1.64% of CPU, a 1.7x speedup saves under 0.7% end to end, and the PR shows no end-to-end number. The tree has also been tuned by regulars before (Uzlopak #2782, tsctx #2840 and #2517), so a structural rewrite of it would invite a long review for a sub-1% gain.

### hono fork #1 perf(cookie): avoid split/regex allocations and add direct name lookup in parse() (closed 12-17)

- Index scanning plus char-code validators instead of `split(';')` and two regexes per pair, and an `indexOf(name)` fast path for single-cookie reads; 2.59x on `parse(10 cookies, 'session_id')`. Found by profiling `app.fetch()` (parse ~8.25% self time).
- **Why dropped (my read):** hono's CONTRIBUTING has an AI policy that lets a maintainer "close your issue without notice and block your account" regardless of whether AI was used, which raises the cost of a +153/-47 rewrite of a security-relevant parser. The `indexOf(name)` fast path also needs boundary reasoning (substring collisions inside other names and values) that is easy to get subtly wrong. Undici and hono were closed in the same minute, which looks like a queue triage on the same day the Playwright PR was bounced.

---

## 10. Cluster synthesis

### What merged, and what that has in common

Every merged PR in this cluster is small: +3/-0, +3/-1, +6/-2, +8/-3, +2/-2, +12/-6, +25/-17, +44/-52 (a mechanical import change). All touch one function or one config line, and each makes one equivalence argument a reviewer can verify from the diff. Median time to merge was about 7 days; the fastest were the correctness-framed ones (strict mode, 2 days; failing benchmarks, 3.5 hours) and the one with the tightest paired-CI benchmark (3998, 18 hours).

Nothing over ~120 changed lines has merged. Everything big is open, rejected, or never left the fork: contrib 4004/4007 (+117/+169, each drew a real bug from Copilot), node:otel (+3,893), moby (+629), hono (+200), undici TST rewrite, the 3938 bundle.

### How claims are scoped

The best bodies bound the claim three ways:
- **By input:** lz4 "inputs < LZ4_minLength" and "one-shot APIs", with the >= 13 B control flat; zlib-ng per-file times including the -0.5% and -1.4% rows; node zstd reuse capped at 256 KiB with the `clevels.h` reason; Playwright tables that show 1 and 10 masks unchanged.
- **By build:** contrib reports CJS and ESM separately and says when ESM shouldn't move (3941).
- **By share of the component:** "log sending adds about 31.0k per line, and this change removes about 30% of that"; "This app has about 5.7 spans per request and handlers that do almost nothing ... Apps whose handlers do real work will see a smaller relative gain."

The one scoping miss with consequences was amaro: scoped by encoding but not by how much input the function reads, and the maintainer found the +5.3% case.

### Benchmark method, by wave

1. **Collector (11-26):** `benchstat`, 6 runs. Go-native.
2. **Contrib first wave (11-27, Opus):** `perf stat` retired instructions per request or per log line, `taskset`, fixed load rate, N=0 subtraction, alternated rounds, separated ranges, CJS and ESM. Machine-independent and nearly noise-free. All three merged.
3. **Contrib second wave (12-07 to 12-12):** wall-clock req/s with CPU profiles to localize, then 10 shuffled rounds with paired 95% CIs. Merged.
4. **Gemini wave (12-12 onward):** in-process interleaved microbenchmarks reporting ops/s (contrib 3997/4004/4007, amaro, hono, undici), with a "Verification" command list. None of these has merged. The native-code PRs from the same wave are the exception: lz4 (two CPUs, AB/BA, control), zlib-ng (corpus, alignment flags pinned), LLVM (retired instructions, byte-identical objects), zstd (realistic archive, 12 paired rounds). Where a project's culture demanded rigor, he supplied it.

### How he adapts to each culture

- **OTel contrib:** repo template headings, `Refs #6100` (the maintainer's tracking issue), AI disclosure section plus `Assisted-by` trailer citing the OTel GenAI policy, "not applicable: no behaviour change" on the tests checkbox.
- **Collector:** `[component]` titles, the human-authorship checkbox, `[chore]` prefix when asked, `benchstat`.
- **Node core:** `subsystem: lowercase` title, Node's own `benchmark/compare.js`, lineage commit by hash and PR, DCO sign-off, AI disclosure per Node's policy, async_hooks re-entrancy addressed up front.
- **lz4:** follows `AGENTS.md` almost clause by clause (dev branch, C90 nested block, `fullbench-compare.sh`, unit `TEST()`, `NEWS` line in house style).
- **LLVM:** `[Component]` titles, retired instructions, byte-identical `.o` files, lit and gtest suites. Missed the AI-disclosure requirement and the compile-time tracker, and didn't check subsystem direction.
- **zlib-ng:** silesia/calgary corpus plus `benchmark_zlib`, compiler alignment flags, `OPTIMAL_CMP` gating to respect per-target tuning.
- **Playwright:** got this one wrong at first (PR without issue), then switched to issues with gist repros; the project now writes the code itself.

### Ambitious vs surgical

- Surgical changes with a profile line behind them (`Array.from` at 4.7% of CPU, `bind` at 4%, `decodeStrings`, strict mode, named imports, the lz4 tiny-input branch, the RLE 4-byte check) are where the merges come from.
- Ambitious changes fared badly or are parked: the 3938 bundle (no review in 10 days, split into two that merged), contrib 4004/4007 (each carried a correctness bug the bot caught), node:otel (would collide with a collaborator's open PR), moby image-list (+629 with a simulated store), the LLVM legacy-PM cache (correct, measured, and pointed at code the project is retiring).
- When he does go big upstream and it works, it's because the big win sits on a small diff: node#68248 is +45 lines of lib code for 2.2x to 4.3x, built one step past a collaborator's merged change.

### Process habits worth copying

- **Fix the instrument first.** The collector PRs repaired benchmarks that failed on main before claiming any speedup in those packages.
- **Stage on a fork.** He opens the PR against his own fork to see the rendered diff and body, then re-files into the upstream template, sometimes holding it (3998 waited 5 days for 3973). Two cautions from the twins: a stale fork base makes the staging diff lie (lz4 fork showed 20 upstream commits), and trimming can remove honesty (3974 lost its "indistinguishable from noise" CI).
- **Report the nulls.** ESM "no change" (3941), slower cells in the Playwright shadow-root table, zlib-ng's "measured before the final cleanup".
- **Port a mechanism across packages.** The `__toESM` getter fix went from sdk-trace to sdk-logs to graphql; `performance.now()` from the SDK (#7470) to undici.

### What didn't work, and the lesson in each

- **node#66637:** didn't answer a maintainer's "why" for 18 days, then closed. A competing PR deleted the dead flag instead of fixing its index and merged in 2 days. When a fix leaves a feature with no caller, delete the feature; and answer review questions.
- **playwright#44859:** ignored the issue-first rule; after filing issues, the project's agent wrote the fix itself and two issues were closed as "speculative". Read CONTRIBUTING before the first PR in a repo, and argue real-world benefit, not synthetic scale.
- **llvm#251998:** optimized a subsystem being retired. Check where the subsystem is heading before profiling it.
- **amaro#543:** a scope claim ("skip completely") broader than what was measured; the maintainer's reviewer found the input that regresses.
- **contrib#3938:** four changes in one PR got zero review; the same work split into one-change PRs merged.
