# Daniel Lockyer in open-telemetry/opentelemetry-js

Scope: 21 upstream PRs (18 merged, 2 closed by Lockyer himself, 1 open as of 2026-12-19) plus 11 PRs on his own fork `daniellockyer/opentelemetry-js` (all closed, none merged; the fork exists to stage). Data from `gh pr view` dumps in `ossperf/prs/`, plus `gh api` timelines, CONTRIBUTING.md, issue #6100 and AGENTS.md (#7487), read 2026-12-19.

Dates below are 2026. Two eras:

- **March (6514, 6516):** first contact. Repo PR template filled in by hand, benchmark.js output pasted, a flamegraph screenshot.
- **Nov 18 to Dec 13 (7353 to 7471):** 19 PRs in 26 days. A fixed house body (template headings plus a `## Benchmarks` section with tables), `taskset`-pinned runs, `perf stat` instruction counts. From 7409 (Nov 29) the body carries an "AI disclosure" section and commits carry `Assisted-by: Claude Opus 5.5`; from Dec 12 (7468 to 7471) the assistant is `Gemini 4 Neon`, and the measurement method visibly weakens.

Most upstream PR bodies (13 of the 18 merged) say `Refs #6100`, the maintainers' open "Performance improvements" tracking issue (opened by maryliag, 2025-11-12, asking for benchmarks first, then fixes to allocations and serialization). That reference is the license to send unsolicited perf PRs.

## Summary table

| PR | Package | Idea | src lines | Result | Open to merge | Merged by / approvers |
|---|---|---|---|---|---|---|
| 6514 | sdk-trace-base | `Object.entries` to for-in in `Span.setAttributes` | 6 | merged | 51h | dyladan; dyladan, pichlermarc |
| 6516 | sdk-trace-base | same for `addEvent`/`addLink`, plus count variable instead of `Object.keys().length` | 24 | merged | 57h | dyladan; AbhiPrasad, dyladan |
| 7353 | core | `Object.entries` to `Object.keys` index loop in `cleanAttributes` | 6 | merged | 8.5h | pichlermarc |
| 7354 | sdk-trace | `RandomIdGenerator`: `Uint32Array` view, OR-accumulate zero check, `Uint8Array#toHex` | 42 | merged | 26 days | maryliag |
| 7355 | sdk-trace | named imports instead of `import * as api` in Tracer (kills CJS `__toESM` getters) | 87 (renames) | merged | 57 min | pichlermarc |
| 7356 | core | primitive fast path in `isAnyValue` / `maybeAddAttribute` | 29 | merged | 6h | pichlermarc |
| 7361 | core | same primitive fast path in `cleanAttributesInternal` | 10 | merged | 17h | pichlermarc; trentm |
| 7385 | otlp-transformer | one-pass ASCII check-and-copy for strings < 128 chars | 23 | merged | 45h | pichlermarc; legendecas |
| 7386 | otlp-transformer | hex ID decode via 128-entry `Uint8Array` table | 25 | merged | 5.7 days | pichlermarc; legendecas |
| 7387 | otlp-transformer | single-byte varint fast path, cold path split into its own method | 12 | merged | 40h | pichlermarc; legendecas |
| 7402 | sdk-logs | named imports in `LogRecordImpl` (same as 7355) | 55 (renames) | merged | 3.1 days | pichlermarc |
| 7403 | sdk-logs | `Object.entries` to `Object.keys` in `LogRecordImpl#setAttributes` | 5 | merged | 6.3 days | overbalance; pichlermarc |
| 7409 | context-async-hooks | skip `Object.defineProperty(wrapper,'length')` for length 0/1 | 23 | merged | 13.7 days | maryliag |
| 7429 | sdk-trace (bench) | move benchmark input construction out of the timed loop | bench only | merged | 36h | trentm |
| 7431 | core | regex-free parser for 55-char version-00 `traceparent` | 48 | **closed by author, 31 min** | n/a | none |
| 7432 | core | skip `decodeURIComponent` when no `%` in baggage key/value | 9 | merged | 3.2 days | pichlermarc; david-luna |
| 7433 | api | `Baggage#getAllEntries`: for-of push instead of `Array.from` | 6 | merged | 3.1 days | pichlermarc |
| 7468 | instrumentation-http | `arguments` instead of rest/spread in `Server.emit`, guard ignore hooks | 35 | **open** | n/a | Copilot flagged a bug |
| 7469 | instrumentation-http | local `spanEnded` flag replaces `_spanNotEnded` WeakSet | 36 | merged | 25h | maryliag |
| 7470 | instrumentation-http | `performance.now()` delta instead of `hrTime()` tuples for metric duration | 26 | merged | 22h | maryliag |
| 7471 | instrumentation-grpc | 4 bundled changes to the server RPC wrapper | 140 | **closed by author, 7.7h** | n/a | Copilot flagged 2 issues |

Median time to merge across the 18 merged: about 2 days. The fastest (57 min, 6h, 8.5h) were all Nov 18 PRs Marc Pichler picked up the same morning. The slowest (7354 at 26 days, 7409 at 14 days) waited until maryliag swept the queue on Dec 13 with Copilot as first-pass reviewer.

---

## Per-PR notes

### 6514: perf(sdk-trace-base): avoid Object.entries in Span.setAttributes (merged)

- **Change:** `for (const [k, v] of Object.entries(attributes))` becomes a `for...in` loop in `Span.setAttributes`. Also adds a `create spans (10 attributes w/ setAttributes)` case to `Span.bench.ts` (node and browser).
- **Found by:** a flamegraph. The body says that "whilst looking at the performance overhead of OTel" he noticed `setAttributes` was heavier than `setAttribute`, with a CleanShot flamegraph screenshot embedded. He also cites precedent: the same swap had already landed in #5866 and #6287.
- **Proof:** benchmark.js output, before and after, two lines each. `setAttributes` case 842,071 to 1,025,856 ops/s, bolded as a 22% improvement with a rocket emoji. No machine, no Node version, no run counts beyond benchmark.js's "runs sampled".
- **Body:** the repo's PR template filled in, with the unused "Type of change" boxes struck through. About 3,000 chars.
- **Review:** dyladan and pichlermarc approved with no comments. One `fixup!` commit two days in. Merged by dyladan in 51h.
- **Verdict:** merged because it's a 6-line change with in-repo precedent and it adds the benchmark that proves it. Note that 7429, nine months later, found that a sibling bulk-`setAttributes` benchmark was itself mismeasured.

### 6516: perf(sdk-trace-base): optimize Span.{addEvent,addLink} performance (merged)

- **Change:** the same `Object.entries` removal in `addEvent`/`addLink`, plus replacing `Object.keys(attrs).length` inside the loop (quadratic) with a running counter. Adds 128-attribute benchmarks.
- **Found by:** applying 6514 and an earlier commit by AbhiPrasad (b97b488) to the neighbors. Pattern sweep.
- **Proof:** benchmark.js: addEvent (128 attributes) 9,581 to 76,473 ops/s, addLink 9,481 to 76,953 (8x). Raw output, no machine details.
- **Review:** AbhiPrasad ("nice!") and dyladan approved; codecov flagged 2 uncovered lines, nobody cared. He merged main to fix a conflict and posted a one-line comment. 57h.
- **Verdict:** merged. An 8x on a benchmark the PR itself adds, credited to the prior author whose pattern it extends.

### 7353: perf(core): iterate with Object.keys instead of Object.entries in cleanAttributes (merged)

- **Change:** `for (const [key, val] of Object.entries(inAttributes))` becomes `const keys = Object.keys(obj); for (let i = 0; i < keys.length; i++) { const key = keys[i]; const val = obj[key]; ... }`. 6 lines.
- **Found by:** the March pattern carried forward. The body explains who calls it (span start attributes, every `addEvent`, every `addLink`, log records) and why it costs (array of pair arrays per call).
- **Proof:** the first appearance of the November method: Node v26.13.1, Linux, `taskset` single core, baseline `main` at a named SHA, before and after builds alternated "to cancel out drift". Two tables: the function in isolation (median of 7; 2.0x to 2.4x faster, e.g. 128 attributes 41.2 us to 17.8 us) and the package's own `span.js` (addEvent 128 attrs +127%, addLink +102%). He explains the null rows ("create spans" doesn't go through `cleanAttributes`, so no change expected) and gives the end-to-end number with a noise caveat: +15% for 5 attributes, while 1 or 2 attributes are "within run-to-run noise end to end (roughly ±10% on this machine)".
- **Body:** template headings (Which problem / Short description / Type of change / How Has This Been Tested / Checklist) plus a new `## Benchmarks` section. "Type of change" collapsed to one custom box: "Performance improvement (non-breaking, no behaviour change)". Unchecked checklist boxes carry a reason in parentheses. About 2,400 chars.
- **Review:** pichlermarc approved, "looks good; thank you! :)". 8.5h.
- **Verdict:** merged. Tiny, behavior-preserving (he states that `Object.keys` visits the same keys in the same order), with the precedent already accepted.

### 7354: perf(sdk-trace): speed up Node.js RandomIdGenerator with a Uint32Array view and Uint8Array#toHex (merged after 26 days)

- **Change:** three things in one generator: write random words through a `Uint32Array` view of the shared buffer instead of `Buffer#writeUInt32BE` (skips bounds checks; byte order is irrelevant for random bytes), detect all-zero by OR-ing words as they're written instead of a second byte loop, and encode with `Uint8Array.prototype.toHex()` when present (Node 25+), else the old `Buffer#toString('hex')`.
- **Found by:** reading the span-start path; "Hex encoding is most of the cost."
- **Proof:** the most careful table set in the cluster. Node 26 and Node 24 side by side, so both code paths are measured: generateSpanId 178 ns to 87 ns on Node 26 (-51%) and 219 to 193 ns on Node 24 (-12%). Package benchmark (+96% on Node 26). End to end root span +13% (26) / +5% (24). Correctness: 400,000 IDs generated on each version, all well-formed and unique; `Math.random` forced to 0 gives `000...0001` on both paths. He notes CI's matrix (22.15.0, 22, 24, 26) covers both branches.
- **Review:** sat untouched 25 days. On Dec 13 maryliag requested a Copilot review, which asked for deterministic all-zero tests (he added them, commit 5c997709). maryliag then flagged the CHANGELOG entry sitting under an already-released version ("move this to the unreleased section"); he replied "whoops, fixed. the PR was created before that version was released". Then a merge conflict, fixed within 22 minutes of the ask. Approved and merged Dec 14.
- **Verdict:** merged. The delay came from reviewer bandwidth, and the PR's age produced the only friction: stale changelog placement and a conflict. The Copilot test request is the one he'd already done by hand (forced `Math.random`), just not committed as a test.

### 7355: perf(sdk-trace): use named imports from @opentelemetry/api in Tracer (merged in 57 minutes)

- **Change:** `import * as api from '@opentelemetry/api'` becomes named imports (`context as contextApi`, `diag`, `trace`, `SpanKind`...) plus `import type` for types. Renames only.
- **Found by:** a CPU profile, and the sharpest diagnosis in the cluster. In the CJS build, tsdown/rolldown compiles a namespace import into `__toESM(require(...))`, which copies each export as a getter backed by a bound function that V8 can't inline. The `__toESM` getter was 9.4% of samples; loading the same build via `import` gave about 2x throughput. So the discovery was "CJS is slower than ESM for the same code; why?" The repo had migrated from tsc to tsdown on 2026-09-04 (#6293), so this was a regression the build migration introduced and nobody had measured.
- **Proof:** CJS table with 10 cases: bare `startSpan`+`end` 403,022 to 744,327 ops/s (+85%), parent+child +60%. He states a dominance criterion: "the slowest 'after' run beat the fastest 'before' run in every row" except the noted ones. ESM measured over 7 rounds: "no change, within noise", with the overlapping ranges given. Verification includes "Checked `dist/Tracer.cjs` no longer contains `__toESM`", which checks the artifact rather than a proxy.
- **Body:** names the follow-ups ("`sdk-logs/src/LogRecordImpl.ts` and a few in `sdk-metrics` could get the same treatment"), which became 7402.
- **Review:** pichlermarc, "thanks!", merged 57 min after opening. The fastest merge in the cluster on the biggest headline number.
- **Verdict:** merged. A pure rename diff with an 85% win and a mechanism a maintainer can verify by reading the build output.

### 7356: perf(core): add a fast path for primitive values in isAnyValue and maybeAddAttribute (merged)

- **Change:** `isAnyValue()` returns early for string/number/boolean and only allocates its circular-reference `WeakSet` for objects. `maybeAddAttribute()` stores numbers, booleans and in-limit strings directly, after the existing undefined, empty-key and count-limit checks.
- **Found by:** reading the attribute path; most values are primitives but all took the general path, including a `WeakSet` allocation per value.
- **Proof:** CJS and ESM columns side by side: `startSpan` with 5 attributes +16% / +18%, `setAttributes`(5) +20% / +15%; null rows explained (no attributes, `addEvent` uses a different validator). Added two tests for cases the fast path must leave alone (truncation at the limit, non-positive limit) that "pass on `main` and on this branch", i.e. characterization tests.
- **Review:** pichlermarc approved: existing benchmarks "show a noticable improvement". 6h.
- **Verdict:** merged. Fast path guarded so every edge case falls through to the old code, with tests pinning the edges.

### 7361: perf(core): add a fast path for primitive values in cleanAttributes (merged)

- **Change:** the same primitive fast path, now in `cleanAttributesInternal`. 10 lines.
- **Found by:** applying 7356 to the sibling function the same afternoon. He notes `cleanAttributes` runs twice per span (before `shouldSample` with no limits and after with limits).
- **Proof:** the first PR that leads with `perf stat`. He says why: "Wall-clock timings on this machine vary by 5-10% between runs, which is about the size of this change, so I also counted instructions and cycles." 10M direct calls: instructions -8.7% (~220 per call), cycles -12%; 3M spans: -3.6% instructions (~500 per span), -8.4% cycles. Repeat variation under 0.2% for instructions. Wall-clock table follows, labeled as mostly within noise. Also a stacked measurement: on top of #7354, +13.5% CJS.
- **Review:** trentm approved, with an inline comment noting he was "a little surprised" that skipping two function calls and two switch heads moves `perf stat` that much. No change requested. 17h.
- **Verdict:** merged. The honest instrument choice is visible to the reviewer, who engaged with the numbers rather than the code.

### 7385: perf(otlp-transformer): check and copy short ASCII strings in one pass in ProtobufWriter#writeString (merged)

- **Change:** for strings under 128 chars, one loop both checks ASCII and copies bytes, writing just past a reserved 1-byte length prefix. If a non-ASCII char appears, it falls back to the `TextEncoder` path from the same position, overwriting the partial copy. An ASCII string < 128 bytes always has a 1-byte varint length, so the prefix is written after the loop.
- **Found by:** CPU profile of `ProtobufTraceSerializer.serializeRequest` on a realistic batch: `writeString` was about 45% of time.
- **Proof:** a realistic workload he built (3,000 batches of 512 spans, half HTTP server with 13 attributes and half client with 8, 19-attribute resource, ~463 bytes per span). `perf stat`: instructions per span 37.1k to 28.7k (-23%), time per span -20%; no overlap. Output identical (237,018 bytes per batch). Then a `### Package benchmarks` subsection with the repo's own `npm run test:bench` suite, which feeds the public benchmark dashboard: transform 512 spans +24%, 512 spans 100% exceptions (long ASCII) +38%, and which cases didn't change and why. Added length 126 to the existing UTF-8 differential tests (non-ASCII in the last slot under the limit).
- **Review:** legendecas (who owns this code) left two inline comments: a stale comment, and a suggestion to comment the length shortcut and to share the fast path with `writeVarint` in #7387. Lockyer fixed both with separate small commits, replying with SHAs and a reason why the shortcut can't go through `writeVarint` (length is written after the chars). Approved; merged by pichlermarc in 45h.
- **Fork twin:** fork #1 (opened 11-23 20:35, closed 11-24 13:03 with "Opened upstream as open-telemetry/opentelemetry-js#7385"). The upstream body added the whole `### Package benchmarks` table that the fork lacked. Same code.
- **Verdict:** merged. Byte-identical output plus a reviewer who knew the code and wanted to improve it further.

### 7386: perf(otlp-transformer): decode hex IDs with a lookup table (merged)

- **Change:** `intValue(charCode)` with up to three range checks becomes `HEX_VALUES[charCode & 0x7f]`, a 128-entry `Uint8Array`. Non-hex chars now decode to 0 instead of `charCode - 55`, a behavior change he states and bounds ("IDs are validated as hex when spans are created").
- **Found by:** reading the serializer after 7385. Branch prediction reasoning: which branch matches depends on random IDs.
- **Proof:** same 512-span workload. Instructions -2.7%, cycles -5.7%, time -6.7%. He predicts and confirms the shape: "saves more cycles than instructions, as expected from removing hard-to-predict branches." Stacked on #7385: -8.8% cycles. And a deliberate omission: "I haven't included the package's `test:bench` results: their run-to-run variation on this machine is larger than this change." Exhaustive test: all 256 byte values in lower and upper hex against `parseInt`.
- **Review:** legendecas approved silently. Merged 5.7 days later.
- **Verdict:** merged. Small, exhaustively tested, with a cycle-vs-instruction prediction that the data matched.

### 7387: perf(otlp-transformer): add a fast path for single-byte varints in ProtobufWriter#writeVarint (merged)

- **Change:** `writeVarint` writes 0 to 127 as one byte; everything else goes to the old code moved unchanged into `_writeMultiByteVarint()`.
- **Found by:** reading; every field tag, length and enum goes through `writeVarint`, four tags per attribute, almost all < 0x80.
- **Proof and iteration:** v1 put the fast path in `writeTag` only (-5.4% instructions). legendecas suggested putting it in `writeVarint` instead. Lockyer measured that the inline version "made no difference (+0.6% / -1.0%)", diagnosed it as the bigger method no longer being inlined, split the cold path into its own method, and got -6.6% / -7.7% instructions. Both the failed variant and the v1 numbers stay in the body. Exact-byte tests for 0, 1, 127, 128, 300, 2^32-1, -1 and 1/2/3-byte tags.
- **Review:** legendecas approved after the rework. 40h.
- **Verdict:** merged. The reviewer's idea was adopted, measured, and improved on, and the body records the failure that taught the inlining lesson.

### 7402: perf(sdk-logs): use named imports from @opentelemetry/api in LogRecordImpl (merged)

- **Change:** the 7355 fix applied to `LogRecordImpl`.
- **Found by:** the follow-up 7355 promised; a grep for `import * as api`.
- **Proof:** a logs workload shaped like pino instrumentation output (4 attributes, active sampled span, `BatchLogRecordProcessor` with no-op exporter), 1M `emit` calls, `perf stat` with an `N=0` run subtracted to remove startup. CJS: -19% instructions, -20% time. ESM: no change, and he says why it shouldn't change.
- **Review:** pichlermarc approved silently, merged 3.1 days.
- **Verdict:** merged. The sequel to an accepted PR, referenced by number.

### 7403: perf(sdk-logs): iterate with Object.keys instead of Object.entries in LogRecordImpl#setAttributes (merged)

- **Change:** the 7353 fix in `LogRecordImpl#setAttributes`. 5 lines.
- **Found by:** `Object.entries` sweep. Opened the same minute as 7402 with the same workload.
- **Proof:** CJS -19% instructions; ESM -22% instructions, -19% time. All separated.
- **Review:** pichlermarc approved; overbalance merged 6.3 days later.
- **Verdict:** merged.

### 7409: perf(context-async-hooks): skip Object.defineProperty when binding functions with a length of 0 or 1 (merged after 14 days)

- **Change:** `bind(context, fn)` used to wrap with a rest-param wrapper and then `Object.defineProperty(wrapper, 'length', ...)`. Now length 0 skips `defineProperty` (rest-param wrapper already has length 0); length 1 returns `function contextWrapper(this, _arg) { const args = arguments; ... }`; other lengths unchanged.
- **Found by:** an end-to-end profile of an HTTP server with `NodeSDK` + HTTP instrumentation. He counted about 13 binds per request, all length 0 or 1.
- **Proof:** micro: -51% instructions and -52% cycles per bind-and-call. End to end: instructions per request 680k-711k to 615k-653k (-8%, separated over 4 rounds). Tests check that the bound function's `length` property descriptor matches the target's for lengths 0 to 6, built with `new Function`.
- **AI disclosure:** first PR with an `## AI disclosure` section naming Claude Opus 5.5 and citing the OpenTelemetry GenAI policy; commits carry `Assisted-by`.
- **Review:** idle 13 days. Copilot (requested by maryliag on Dec 13) flagged the changelog entry under released 3.1.2; he moved it. maryliag approved and merged.
- **Fork twin:** fork #2, opened 7 minutes earlier, identical body except fully qualified `open-telemetry/opentelemetry-js#6100` (a bare `#6100` on the fork would link to the fork's own issue number).
- **Verdict:** merged. Property-descriptor-level equivalence test answers the obvious reviewer worry.

### 7429: test(sdk-trace): build bulk setAttributes benchmark input outside the timed loop (merged)

- **Change:** benchmark-only. The `setAttributes bulk (100 attributes)` case built a 100-key object inside the timed function; about 7 us of ~24 us per op was input construction.
- **Found by:** the benchmark claimed bulk was 2x slower than 100 individual calls, which contradicted what 6514 established. He chased the instrument instead of "fixing" the SDK.
- **Proof:** bulk 40,497 to 57,928 ops/s, individual unchanged (89,692 vs 90,500), which works as a control.
- **Body:** short (1,263 chars). "No changelog entry: this only changes a benchmark." `Skip Changelog` label applied.
- **Review:** trentm approved and merged, 36h.
- **Verdict:** merged. A PR that makes no SDK claim, earns credibility, and removes a false lead for anyone else.

### 7431: perf(core): parse version 00 traceparent headers without a regex (CLOSED by Lockyer, 31 minutes after opening)

- **Change:** a second, hand-written parser for the common case (exactly 55 chars, version `00`), checking separators and lowercase hex with `charCodeAt` and rejecting all-zero IDs; everything else falls back to the existing regex. 48 src lines added beside the regex, plus tests and a new benchmark file. 141 lines total.
- **Found by:** reading `W3CTraceContextPropagator#extract`, which runs on every incoming request. No profile is cited (unlike 7432 and 7433 the same morning, which both quote a profile share).
- **Proof:** a 2,000,000-input randomized differential check against the old regex parser, 0 mismatches. Benchmark: extract +60%, extract + tracestate +69%.
- **Closure:** closed by daniellockyer at 08:52, no comment, no review, no maintainer interaction (timeline: `closed daniellockyer 2026-12-06T08:52:44Z`; branch deleted Dec 11). The other two PRs from that morning (7432 at 08:26, 7433 at 08:51) merged. 7433 opened one minute before 7431 closed.
- **My read (inferred, not stated anywhere):** three plausible reasons, any one enough.
  1. It adds a parallel parser for a security-sensitive, spec-defined header, so the repo would carry two implementations to keep in agreement. Maintainers later hardened the same parser themselves (maryliag's #7492/#7493, "reject oversized traceparent and tracestate", Dec 15-16), which shows they treat it as security surface.
  2. The benchmark contains its own failed control. The "future version (regex fallback)" row, which runs unchanged code, moved 886,768 to 1,146,943 ops/s (+29%). The body explains the row as "the fallback path is not slower", but a +29% move on untouched code says the harness noise is around the size of the claim. Every other PR in this period would have refused to publish that.
  3. Its size and shape (new code path beside the old one, 141 lines) sit outside the 5-to-40-line pattern of everything else he got merged.
- **Verdict:** self-withdrawn. Of the four Dec 6 PRs it's the only one that adds a code path instead of removing work from an existing one.

### 7432: perf(core): skip decodeURIComponent for baggage keys and values without percent escapes (merged)

- **Change:** `decodeIfEncoded(v) = v.indexOf('%') === -1 ? v : decodeURIComponent(v)`. A string with no `%` can't contain an escape, so output is identical and the call can't throw.
- **Found by:** CPU profile of baggage extraction: 42% of samples in `parsePairKeyValue`, mostly decode calls.
- **Proof:** the package benchmark (`parsePairKeyValue.js`): simple +92%, with metadata +76%, URI-encoded unchanged (the control), complex +23%. End to end extract +44%. Plain ops/s, no `perf stat`, no `taskset` statement. Shorter body (1,940 chars). Added a malformed-escape test (still dropped, neighbors kept).
- **Review:** david-luna and pichlermarc approved, 3.2 days.
- **Verdict:** merged. The URI-encoded row is a real control that didn't move.

### 7433: perf(api): build Baggage#getAllEntries with a for-of loop instead of Array.from (merged)

- **Change:** `Array.from(this._entries.entries())` becomes a for-of push loop. Each entry is still a fresh `[k, v]` array, so callers still can't mutate baggage; a new test mutates the result and checks the baggage. Notes `api` compiles to ES2017 so for-of isn't downleveled.
- **Found by:** CPU profile of baggage injection: 37% in `getAllEntries`. `Array.from` is on the same sweep list as `Object.entries`.
- **Proof:** new `api` benchmark: 3 entries 1.97M to 13.9M ops/s (7.1x), 20 entries 2.7x. End to end inject +65%.
- **Review:** pichlermarc "thanks!", 3.1 days.
- **Verdict:** merged. Note that `api` is the most conservative package in the repo and this still landed, because the change is 6 lines with an immutability test.

### 7468: perf(instrumentation-http): avoid rest-args allocation in Server.emit and guard ignore hooks (OPEN)

- **Change:** `(event, ...args)` + `original.apply(this, [event, ...args])` becomes `original.apply(this, arguments)`; skip `safeExecuteInTheMiddle` and two closures when no ignore hook is configured.
- **Found by:** reading the instrumentation for allocations, Gemini-assisted (disclosed).
- **Proof:** a new kind of harness: "interleaved A/B benchmark ... in the same process, mocking `http`/`https` `EventEmitter`s". ops/s only, bold percentages (`server.emit (non-request)` +44.6%). No `perf stat`, no `taskset`, no baseline SHA.
- **Review:** Copilot (requested by maryliag Dec 13) found a real bug: caching `config.ignoreIncomingRequestHook` and calling it bare drops the `this` the old code supplied, so a hook that reads config through `this` throws, `safeExecuteInTheMiddle` swallows it, and previously ignored requests start being traced. He force-pushed `.call(config, request)` on Dec 15. No human review since.
- **Fork twin:** fork #5, opened 6 minutes earlier, in the agent's native format (`## Summary`, `## Benchmark Results`, `## Verification`, numbered bold bullets). Upstream reflowed it into the repo template headings and added the checklist.
- **Verdict:** open. The only merged-quality-looking PR in the cluster that shipped a behavior regression, found by a bot. It bundles two unrelated changes (emit args, hook guard), which is also new for him.

### 7469: perf(instrumentation-http): replace _spanNotEnded WeakSet with local spanEnded flag (merged)

- **Change:** drop the instance-wide `WeakSet<Span>` used to avoid double-ending spans; outgoing already guarded all 4 completion paths with `responseFinished`, incoming gets a local `spanEnded` boolean for its 3 paths.
- **Found by:** reading; Gemini-assisted. Discovered through a split (see fork #7 below).
- **Proof:** same mocked in-process harness: +4.5% to +9.2%. He added regression tests for the incoming guards (repeated errors, synchronous listener throw).
- **Review:** Copilot "Approval recommended". maryliag approved ("thank you for working on this"), asked for a conflict fix, merged in 25h.
- **Fork twin:** fork #8, whose branch later had main merged into it (23 files, +1,684 lines), so the fork diff is unreadable. Fork #7 was the combined version.
- **Verdict:** merged. The enumeration of every completion path in the body is what makes a "remove the safety net" PR reviewable.

### 7470: perf(instrumentation-http): use performance.now() instead of hrTime() for metric duration (merged)

- **Change:** `startTime = hrTime()` ... `hrTimeToMilliseconds(hrTimeDuration(startTime, hrTime()))` becomes `performance.now()` and a subtraction. The body counts 7 `[seconds, nanos]` arrays per request avoided.
- **Proof:** mocked harness, +2.4% to +7.4%.
- **Review:** Copilot approval-recommended, maryliag approved and merged in 22h.
- **Fork twin:** fork #10, same code, agent-native body.
- **Verdict:** merged. 26 lines, net -7, removes imports.

### 7471: perf(instrumentation-grpc): optimize server RPC hot path (CLOSED by Lockyer, 7.7h after opening)

- **Change:** four separate changes in one PR: conditional `sendMetadata` wrapping, removing a nested `context.with()` by passing the extracted context to `startSpan`, a module-level metadata getter that returns `undefined` for missing keys, and replacing `JSON.stringify(spanOptions)` in a debug call. 140 src lines plus a new 206-line test file.
- **Proof:** mocked harness, +39% to +56%.
- **Closure:** maryliag requested a Copilot review at 15:05; Copilot reported two medium issues at 15:09: (1) capturing the response-metadata callback freezes config for in-flight RPCs, so `setConfig()` changes are ignored (a behavior change), and (2) the new test suite leaves process-wide require hooks enabled and can leak into later suites. Lockyer closed it at 16:41 without comment. No fork twin and no reopened split.
- **My read:** a bundle of four concerns, at least one with a semantic change, with a large new test file in a package he hadn't touched before, opened after the repo's maintainer had just spent a day merging his queue. Splitting would have meant four PRs, and the config-freezing issue needed a design answer. Withdrawing was cheaper than defending. On Dec 16 the repo added AGENTS.md (#7487, body: "Agents runnin' wild") and an "Agree on the approach first" CONTRIBUTING section; 7471 is exactly the kind of PR that section targets.
- **Verdict:** self-withdrawn after a bot found a real behavior change.

---

## The fork PRs (`daniellockyer/opentelemetry-js` 1 to 11)

The fork was created 2026-03-21 09:16, 31 minutes before 6514, as an ordinary contribution fork. Staging PRs on it start Nov 23. None received a review or comment from anyone else; they function as a preview surface (rendered body, diff against fork `main`) and, from Dec 12, as a scratchpad for agent output.

| Fork | Title (short) | Upstream twin | Lag | What changed on the way up |
|---|---|---|---|---|
| 1 | writeString one pass | 7385 | 16h | added `### Package benchmarks` table (repo's `test:bench` numbers); later review commits upstream |
| 2 | bind length 0/1 | 7409 | 7 min | only `Refs open-telemetry/opentelemetry-js#6100` became `Refs #6100` |
| 3 | experiment: span creation 2-4x cheaper | step 1 only = 7354 (opened earlier) | n/a | never went up as a whole |
| 4 | avoid extra clock read when starting a span | none | n/a | never went up |
| 5 | Server.emit rest args + hooks | 7468 | 6 min | agent `## Summary` format reflowed into repo template |
| 6 | avoid URL / URLSearchParams allocations | none | n/a | never went up |
| 7 | parseHostHeader split + WeakSet (combined) | split into 8 + 9 after 4 min | n/a | split to attribute the gain |
| 8 | WeakSet to spanEnded | 7469 | 3 min | template reflow, tests listed |
| 9 | parseHostHeader without split | none | n/a | measured as noise; dropped |
| 10 | hrTime to performance.now() | 7470 | 1.5 min | template reflow |
| 11 | instrumentation-fetch URL parsing | none | n/a | never went up |

All 11 were closed in two cleanup passes: Dec 11 ~17:40 (fork #4, alongside deleting 7431's branch) and Dec 13 09:10-09:11 (everything else at once).

### What the staging caught

- **Fork #7 to #8 + #9 is the clearest win.** The combined PR measured +5.8% to +12.1%. He split it 4 minutes later; #9 alone measured -4.5% to +0.9%, and its body says so: the standalone impact is "within end-to-end measurement noise", and "essentially all of the gain from the combined PR came from removing the `_spanNotEnded` `WeakSet`". Only #8 went upstream (7469). That's per-hunk attribution done right: the no-op hunk never reached a maintainer.
- **Body reformatting.** The Gemini-era fork bodies (5, 6, 7, 8, 9, 10, 11) all use `## Summary` / `## Benchmark Results` / `## Verification`. Every upstream twin is rewritten into the repo's template headings with `Type of change` and `Checklist`, and gets the AI disclosure. Fork #6, #9 and #11 never got the disclosure section, consistent with them never being promoted.
- **Fork #1 to 7385:** the upstream version added the repo's own `npm run test:bench` numbers, i.e. the dashboard maintainers already watch. The fork version only had his custom harness.

### Why the unpromoted experiments stalled (inferred; none carries a comment)

- **#3 "experiment: make span creation 2-4x cheaper"** (290/38 lines, 7 commits, Claude-assisted). The body itself says "Not intended to merge as one PR". It's a hillclimb table: one commit per step, each measured against the previous, in instructions/cycles per span. `main` 9,001 / 4,082 to 4,359 / 1,945 for a bare span (2.1x fewer cycles), 4.0x for sampler-dropped spans. Its own "Compatibility" section lists why it can't go up: step 2 (skip the second `cleanAttributes` pass) is wrong for custom samplers that mutate attributes; steps 3 and 6 (lazy hex IDs in a `LazySpanContext`, times kept in ms until read) turn `traceId`, `spanId`, `startTime`, `endTime` and `duration` into prototype getters, so `{ ...spanContext }` and `Object.keys()` would lose them; step 5 swaps `Math.random()` for a `crypto.getRandomValues` pool, changing the randomness source. Step 1 had already gone upstream as 7354. The rest needs a design conversation in #6100, which the repo's Dec 16 "Agree on the approach first" rule now requires anyway. He also found the floor: `Date.now()` plus two `performance.now()` calls cost about 700 cycles, so a span can't drop much below ~800 cycles. That's a useful map of where the remaining cost is, and the reason I think he parked it rather than abandoned it.
- **#4 "avoid an extra clock read and timeOrigin lookup when starting a span"** (29/6, tested, -6% to -10% instructions, Claude-assisted). It looks upstream-ready by his own standards. My guess: it edits `SpanImpl`'s `_performanceOffset` / `_getTime` logic, and an open PR from another contributor, #7256 ("keep timestamps on the wall clock after the host sleeps in browsers", open since Oct 30), rewrites the same `timeOrigin` handling in `core/src/common/time.ts`. Sending a perf tweak into code under an active correctness fix invites a conflict and a "wait for #7256". The body also spends a paragraph proving sinon fake timers still work, a sign he knew test-tooling breakage was the risk. Speculative.
- **#6 "avoid unnecessary URL and URLSearchParams allocations"** (96/30 in `utils.ts`, Gemini-assisted, +23% to +47%). Adds a hand-rolled `isSimpleOriginFormPath` URL classifier and a `mayNeedQueryRedaction` pre-check that skips redaction of sensitive query params when it decides they can't match. That's the 7431 problem again (a second parser beside the platform's) but on a redaction path, where a false negative leaks secrets into telemetry. Hard to defend; easy to drop.
- **#9:** measured as noise by his own harness. Correctly dropped.
- **#11 "instrumentation-fetch"** (94/56, Gemini-assisted, `redactUrl (no query)` 8.2x). Browser package, and the body admits the Karma browser tests weren't run ("no Chrome binary installed in container"). Also touches URL redaction. Two reasons a careful contributor wouldn't send it.

The pattern: everything promoted from the fork removes work from an existing path with an equivalence argument. Everything left behind either adds a parallel implementation (6, 11, and upstream 7431), changes observable behavior (3), couldn't be verified on its real platform (11), or measured as noise (9).

---

## Cluster synthesis

### 1. Repeated patterns (find-and-replace sweeps)

| Pattern | PRs | Typical size |
|---|---|---|
| `Object.entries` to `for...in` / `Object.keys` index loop | 6514, 6516, 7353, 7403 | 5-6 src lines |
| `import * as api` to named imports (CJS `__toESM` getter cost) | 7355, 7402 | renames only |
| Primitive fast path before a generic validator/copier | 7356, 7361 | 10-29 lines |
| Short-circuit a builtin when the input can't need it (`%` check before `decodeURIComponent`, length 0/1 before `defineProperty`) | 7432, 7409 | 9-23 lines |
| `Array.from(iterator)` to a plain loop | 7433 | 6 lines |
| Hot-path micro-encoding (lookup table, single-byte varint, one-pass ASCII) | 7385, 7386, 7387 | 12-25 lines |
| Drop per-call allocations: rest/spread, `WeakSet`, `[s, ns]` tuples | 7468, 7469, 7470 | 26-36 lines |

The sweep structure is explicit in the bodies: 6514 cites #5866 and #6287 as prior instances; 6516 cites 6514 and b97b488; 7355 lists the files for the next sweep and 7402 says "This is the same issue #7355 fixed"; 7403 says "This is the same pattern #7353 removed"; 7361 says "This is the same fast path #7356 added". Each sweep PR spends its first paragraph pointing at an already-merged twin. A reviewer who approved the first one approves the next in seconds (7353: 8.5h; 7355: 57 min).

### 2. The body template he converged on (Nov 18 onward)

The repo template, kept, with one section bolted on:

```
## Which problem is this PR solving?
Refs #6100
<who calls this, how often, and what it costs; profile share if there is one>

## Short description of the changes
<the mechanism in 1-3 sentences or bullets; the equivalence argument ("Object.keys and Object.entries return the same keys in the same order"); which edge cases still take the old path>
<"I added N tests for X. They pass on main and on this branch.">

## Benchmarks
Node.js v26.13.1, Linux, pinned to one core with `taskset`, baseline `main` at <sha>.
<workload description>. Before and after builds alternated over three rounds; medians.
Instructions/cycles from `perf stat` (3 repeats per build), N=0 run subtracted.
| Measurement | CommonJS before -> after | ESM before -> after |
<"The before and after ranges were separated in every row.">
<null rows explained; noise acknowledged; stacked-on-#NNNN numbers>

## Type of change
- [x] Performance improvement (non-breaking, no behaviour change)

## How Has This Been Tested?
- [x] <package> unit tests (N passing)
- [x] eslint and tsc

## Checklist:
- [ ] Unit tests have been added (none needed; existing X tests cover the behaviour)
```

Length 1,900 to 3,850 chars. Tables yes, `<details>` blocks never, headings only from the template plus `## Benchmarks` (and once `### Package benchmarks`). Bold appears at most once or twice per body in Nov (7353's `**+127%**`); it multiplies in the Gemini-era bodies (every percentage bolded). Emoji disappears after March.

Recurring moves worth copying:

- **Name the callers and the frequency first** ("runs twice for every span started with attributes"; "about 13 functions per request").
- **State the equivalence argument in words** before any number.
- **Characterization tests** that "pass on `main` and on this branch", so the test proves behavior was preserved rather than proving the new code.
- **Explain every null row.** "No change is expected there" appears in nearly every Nov body.
- **Switch instruments when wall clock is too noisy**, and say so (7361). Report the non-result (7386 leaves out `test:bench` because its noise exceeds the effect).
- **Keep the failed variant in the body** (7387's inline fast path that didn't inline; 7354's Node 24 fallback numbers).
- **Report CJS and ESM separately** once he learned (7355) that they diverge in this repo.
- **Stacking numbers:** "On top of #7354..." shows the PRs compound without double-claiming.

### 3. Cadence

- Mar 21: 2 PRs in 62 minutes.
- Nov 18: 5 PRs (06:58, 07:15, 07:36, 08:50, 16:01). Four of them merged the same day.
- Nov 24: 3 PRs (7385 at 12:59, 7386 and 7387 both at 17:19:4x). Their code commits are all from Nov 23 18:46 to 19:00, 14 minutes apart, so the PRs batch a prior evening's work.
- Nov 27: 2 PRs in the same minute (7402, 7403), same workload table.
- Nov 29: 1 (7409).
- Dec 6: 4 PRs in 55 minutes (7429 at 03:56, then 7431/7432/7433 from 08:21 to 08:51); 7431 withdrawn at 08:52.
- Dec 12: 3 PRs in 40 minutes (7468, 7469, 7470), each 3 to 6 minutes after its fork twin.
- Dec 13: 1 (7471), withdrawn same day.

So: bursts of 2 to 5 single-concern PRs on one day, then 2 to 6 quiet days while they're reviewed. Source churn per PR 5 to 55 lines (median about 23); the two closed upstream PRs are the two largest after the rename-only 7355 (7471: 140, 7431: 48 plus 93 of tests and bench). Each PR has exactly two commits at open: the code commit, then `chore: add changelog entry` 13 to 33 seconds after PR creation, since the entry needs the PR number. That timing says the changelog step is scripted.

### 4. What the maintainers rewarded

- **Small diffs with an argument a reader can check without running anything.** The four fastest merges (7355 57 min, 7356 6h, 7353 8.5h, 7361 17h) are all under 30 logic lines or pure renames.
- **Precedent.** Sweep PRs citing a merged twin merged fastest and with one-word approvals ("thanks!").
- **The repo's own benchmarks.** pichlermarc's approval on 7356 cites "existing benchmarks of functions that use this internally". 7385's upstream version added the `test:bench` dashboard numbers the fork lacked.
- **Engagement with reviewers' ideas.** legendecas's suggestion on 7385 turned 7387 into a better PR; Lockyer replied with commit SHAs and measurements within a day.
- **Fast turnaround on chores.** Merge conflicts fixed in 22 minutes (7354) and about 3 hours (7469); changelog moves same day.
- **Reviewer set:** pichlermarc (Marc Pichler, maintainer) approved or merged 12 of 18; legendecas owned the otlp-transformer three; trentm, david-luna, overbalance, dyladan and AbhiPrasad one or two each; maryliag cleared the backlog on Dec 13-14 with Copilot as first-pass reviewer (7354, 7409, 7469, 7470). Copilot's findings were real every time (deterministic zero-ID tests, two stale changelog placements, the `this` bug in 7468, both issues in 7471).
- **Changelog discipline is enforced.** Every behavior-touching PR carries an entry; the benchmark-only 7429 got `Skip Changelog` with a one-line reason. The only review friction on merged PRs was changelog placement after a release overtook an idle PR.

### 5. What got rejected (all self-withdrawn)

No maintainer closed or rejected any of his PRs. Both closures are his own:

- **7431** (traceparent without regex): closed at 31 minutes, no interaction. Adds a parallel parser for a security-relevant header, and its benchmark's control row moved +29% on unchanged code.
- **7471** (gRPC server path): closed 90 minutes after Copilot found a config-semantics change and a test-isolation leak. Four concerns in one PR, 346 lines.

Plus the never-sent fork work: #3 (behavior changes, needs design discussion), #4 (probably collides with open #7256), #6 and #11 (parallel URL parsing on a redaction path; #11 untested in a browser), #9 (noise).

And one quality dip that still merged: the Dec 12 Gemini-era PRs replaced `taskset` + `perf stat` + baseline SHA with an in-process A/B against mocked `EventEmitter`s, reported in ops/s with every percentage bolded. 7469 and 7470 merged anyway (small, obviously correct), but 7468 shipped a real `this`-binding regression that only Copilot caught. The rigor that made the Nov PRs reviewable on sight was the part the second assistant didn't carry over.

### 6. Context the repo added after this run

On 2026-12-16, three days after 7471 closed, the repo merged #7487 (JamieDanielson; PR body: "Agents runnin' wild"), adding `AGENTS.md` (symlinked as `CLAUDE.md`) and a CONTRIBUTING section "Agree on the approach first". AGENTS.md tells agents not to write PR descriptions themselves ("Prompt the user for the content of each section of the PR template and use their answers verbatim"), not to post AI-generated comments, to keep each change to one problem, and to use `Assisted-by:` but not `Co-authored-by:` (which breaks EasyCLA). The policy postdates every PR here and can't be attributed to Lockyer specifically (another contributor's 7472, a lazy-load sdk-node perf PR, was also closed Dec 13), but anyone repeating this playbook in this repo from now on writes the body themselves and agrees non-trivial changes in an issue first.

### 7. The fork-staging workflow, as practiced

1. Do the work on a branch in the fork. Open a PR against the fork's `main` with the body you intend to post upstream, with fully qualified cross-repo refs.
2. Read the rendered body and diff there. For agent-generated bodies, this is where the agent's native format gets rewritten into the repo's template.
3. Use the fork PR to attribute gains: split combined changes into one PR per hunk group and measure each (7 into 8 + 9). Drop any that measure as noise.
4. Open upstream, then immediately push the changelog commit carrying the new PR number. Close the fork PR with a pointer ("Opened upstream as ...") or leave it for a batch cleanup.
5. Parked experiments stay on the fork as a record (fork #3's hillclimb table is the best map of remaining span-creation cost in the repo), without spending maintainer attention.

The lag between fork and upstream shrank from 16 hours (fork #1, Nov 23-24) to 1.5 to 7 minutes (Dec 12). By the end, the fork step was a formatting and splitting pass rather than a cooling-off period. It was never mandatory: 14 of the 18 merged PRs had no fork twin (only 7385, 7409, 7469 and 7470 did), and neither did the two he withdrew (7431, 7471). The fork earned its keep on the PRs that bundled or that came from an agent's draft.
