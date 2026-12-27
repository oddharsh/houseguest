# What 4 Node perf PRs teach about speedups

On 2026-12-27 (UTC), anonrig, a Node and undici member, opened 4 performance PRs in 24 minutes: [node#68634](https://github.com/nodejs/node/pull/68634) (web streams), [undici#6473](https://github.com/nodejs/undici/pull/6473) (fetch and `Headers`), [node#68635](https://github.com/nodejs/node/pull/68635) (`URL`), and [node#68636](https://github.com/nodejs/node/pull/68636) (`TextEncoder` and `TextDecoder`). No human had reviewed any of them when this page was written, so they show technique and say nothing yet about what merges.

The merge signal comes from earlier work: 31 perf PRs the same author opened in Node since 2026-07-01, and 3 in undici. It also draws on 9 PRs mcollina landed on the same web streams files between September and November. Data came from `gh pr view`, `gh pr diff`, and the review APIs. I read the undici and URL diffs in full, and only parts of the web streams and encoding diffs. `ossperf.md` covers the same question for a contributor from outside the project.

## Take-homes

1. **The speedups come from deleting work the common caller never needed.** The code is worth copying as a list of things to look for.
2. **A new data layout moves cost to whoever reads it.** undici#6473 makes `Headers.get` 86% cheaper and the header rebuild before each dispatch 43% dearer. Its table has no row for the rebuild.
3. **A number doesn't answer a maintainer who objected to the shape of the code.** undici#6473 repeats a rewrite that is still open with changes requested, and never mentions it.

## Where the time went

| Pattern | Example | What made it safe |
|---|---|---|
| Build a rare reader's data only when that reader shows up | #68635 builds `URLContext` only for `util.inspect(url, { showHidden: true })` | A test pins the inspected fields, including the `4294967295` sentinels |
| Format error context only on the error path | #6473 stops building `` `${argument}[${i}]` `` for every array element | Symbols, the one value that throws there, still get the full label |
| Check before allocating | #68635 parses first, so `URL.parse(invalid)` returns `null` with no `URL` built (3.29x) | Same `null` result |
| Return the input when the output equals it | #68635 has the binding answer "reuse the input" when the serialized href matches | A byte comparison in C++ |
| Merge passes over one string | #6473 validates and lowercases a header name in one loop over a 128-entry table | Tests keep the WebIDL conversion order |
| Keep numbers in the engine's cheap form | #68635 stores "missing" as `-1` in an `Int32Array`; `4294967295` needed a heap number | `>>> 0` restores the old value where it's visible |
| Share one function across instances | #68634 calls the user's `transform` directly, with no wrapper closure per stream | None added; the PR touches no test file |

## How they tested the fast paths

undici#6473 is the one to copy. Each fast path has conditions that send a caller back to the slow path, and the tests go after those. They cover an array that grows or shrinks during conversion, an overridden `Symbol.iterator`, a `Proxy` around `Headers`, a double byte-order mark.

It also caught an ownership change. `Buffer.concat` had been copying single-chunk bodies, so nobody downstream could see the caller mutate a chunk. The fast path returns a view of the caller's memory. The PR adds a copy in `Cache#put` and a test that mutates the chunk afterwards.

node#68635 loops 2,000 times in its test, because V8 calls the fast C++ entry point only from optimized code. A single call would have tested the old path.

## Checking the undici numbers

The PR's table has 20 rows and none for iteration or for rebuilding the header object. On undici#5699, tsctx had written that iteration "appears to be more important in typical usage." I counted retired instructions per operation on the PR (`124d9f15`) and its merge base (`1c131243`): Node 26.15.1, Apple M3 Max, 7 alternated rounds, 10 headers, median and range.

| Operation | Base | PR | Change |
|---|---:|---:|---:|
| `get('Content-Type')` | 1,742 [1,669-1,802] | 246 [173-257] | -85.9% |
| Iterate, sorted cache warm | 4,627 [4,505-4,757] | 4,734 [4,500-4,801] | within noise |
| Iterate after a `set` | 10,119 [9,992-10,151] | 9,624 [9,111-9,924] | -4.9% |
| `HeadersList.entries`, read by dispatch | 2,901 [2,827-2,926] | 4,135 [4,069-4,239] | **+42.6%** |
| `new Headers(object)` | 34,958 [34,595-35,490] | 26,150 [25,892-26,590] | -25.2% |
| `new Request(url, { headers: Headers })` | 33,275 [32,956-33,751] | 27,908 [27,592-28,200] | -16.1% |
| `new Request(url)` | 7,120 [6,826-7,629] | 7,142 [7,033-7,377] | within noise |
| Control: `new URL()` | 1,427 [1,369-1,529] | 1,443 [1,405-1,521] | within noise |

The `get` row agrees with the PR's own -83.8%. The regression has a cause in the diff: original header casing moved to a side map, so `entries` now does a second lookup per header. A `fetch` that builds headers from an object still comes out ahead, since construction saves about 8,800 instructions and the rebuild adds about 1,200. The limits: one machine, one mix of header names, and instructions rather than time.

Wall clock couldn't have shown any of this. The machine had a load average near 330, and the first attempt read `get` at 1,458 ns on the base, with quartiles from 916 to 1,750. The instruction ranges above stayed within about 7% of their medians, apart from the `get` row on the PR.

## What the bodies leave out

- **Unexplained losses (#68634).** The table prints 4 losses between 4.7% and 8.3% without a word about them. Three are creation rows: `TransformStream` (-4.7%), `ReadableStream` (-5.7%), and `tee()` (-6.6%). mcollina's node#66643 had raised 2 of those by 66.7% and 9.0% two months earlier.
- **Missing rows (#68636).** `text-encoder.js` has 24 configurations and the table shows 16. `encode` on one-byte strings is absent at every length, and the body doesn't say so.
- **Instruments that differ.** #68635 ran `compare.js` with 15 runs and significance stars. #68636 ran 5 and gives neither spread nor significance.
- **The argument.** All 4 bodies list changes file by file. A reviewer has to work out from the diff why each output can't differ.

## What merged before

Node lands most PRs by closing them, so GitHub shows a landed PR as CLOSED. "Landed in `<sha>`" in the comments tells the two apart. Counted that way, the 31 earlier PRs split into 14 landed, 14 open, and 3 the author closed.

- **Size.** The largest that landed adds 565 lines. The 3 that add more than 600 (node#64393, node#65332, node#66211) have been open since July, August, and September. The 4 new ones add 662 to 1,315. Small isn't enough by itself: node#66177 adds 6 lines and has had no review since September.
- **The model body.** node#66165 landed with 6 added lines. Its argument is one sentence, "An IPv6 address always contains `:`, so reject those strings first," followed by the inputs that keep the old path and a flat IPv4 row.
- **A series beats a bundle.** mcollina's 9 web streams PRs add 7 to 266 lines each, and all 9 landed. Each names one cost, and most link the round before. node#68634 covers the same files in one PR.
- **Splitting is the standard request.** Reviewers asked for it on node#67109, undici#5701, and undici#5702. #5701 went from a bundle to +2/-3 and merged, once tsctx pointed at a default set in the wrong place.
- **Shape can outweigh speed.** On undici#5699 tsctx requested changes because the rewrite left the spec's steps, duplicated shared validation, and sped up calls made a few times per object. undici#6473 has the same storage design, writes the name-scanning loop 3 times, and removes more of the step comments.
- **Dropping a null result costs nothing.** The author closed node#66147 the day it opened: "A/B numbers show no startup, RSS, or thread-count win."

## What houseguest took from this

1. **`proof.md`, Performance:** retired instructions on macOS through `/usr/bin/time -l`, with no Linux container. Every reader of a changed data layout gets a benchmark row, and the whole matrix gets reported with a cause for each loss.
2. **`recon.md`, Predict the objections:** an earlier attempt with a standing objection has to be answered before a second one goes up, including the user's own.
3. **`sweeps.md`:** a new sweep, "Work done for a rare reader," and 2 more checks on "Generic path for the common case." One tests each exit from the fast path, and the other asks who owns the memory once a copy goes away.
4. **`pr-copy.md`:** losses and missing rows go above the fold.
