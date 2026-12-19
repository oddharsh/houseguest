# Daniel Lockyer: Ghost (2019 to 2025) and Gumroad (2025)

Sources: the downloaded PR JSON and diffs in `ossperf/prs/`, plus `gh` lookups on 2026-12-19 for reverts, follow-ups, his closed Gumroad PRs, and the current state of the code. Everything here is read-only; nothing was posted.

Two corrections to the brief before the per-PR notes, because they change the lessons:

1. **His first two Ghost PRs were outsider PRs.** In #10758 (May 2019) and #11337 (Nov 2019) he shows as `CONTRIBUTOR` under the handle `neosilky`, and core staff merged them. By #11679 (March 2020) he merges his own PRs. So the Ghost set has a 2-PR outsider prologue, then 5 years of insider work.
2. **At Gumroad he wasn't a drive-by bounty hunter.** GitHub lists him as `CONTRIBUTOR`, but he merged 7 of these 9 PRs himself, cited an internal Antiwork Slack thread in a revert (#582), and enabled `stackprof` in production (#276). He was a trusted contractor with write access and production profiling. I couldn't verify a bounty on any of these: Gumroad has since disabled GitHub Issues, so #234 and #274 return HTTP 410.

## Ghost core and friends

### TryGhost/Ghost#10758: Speed up Ghost boot time (2019-05, outsider)
- **Change:** swapped the pure-JS `keypair` RSA generator for the native `rsa-keypair` in `models/settings.js`. 3 files, +10/-11.
- **Found by:** profiling boot. The body includes a flame graph and says key generation was about 25% of boot ("Flat section in the middle with red at the top"). Then a Benchmark.js comparison of alternatives.
- **Proof:** `keypair` 3.99 ops/s ±34% vs `rsa-keypair` 48.53 ops/s ±8%; dev boot about 2.1s to 1.7s on his laptop. The merging maintainer (allouis) saw 4.5s to 2.2s.
- **Review path:** 27 days, 13 comments. Kevin Ansfield flagged Ghost's policy against native deps, then spotted the deeper fix: the keypair sat in `dynamicDefault`, so Ghost generated it on every boot even when the setting already existed. allouis merged anyway.
- **Revert:** Kevin reverted it 5 days after merge (`3229de75f`, 2019-06-26): "`rsa-keypair` is a binary dependency that was failing to install for a lot of users." The durable fix landed 9 days later from Fabien O'Carroll (#10816, `90bb40ed8`): memoize the keypair and generate dynamic defaults only when used.
- **Verdict:** right diagnosis, wrong fix. The profile found a real 25%; the native dependency broke installs. The lesson he took: remove the work from the hot path instead of making it faster with a riskier dependency. Every later Ghost PR follows that rule.

### TryGhost/Ghost#11337: Deferred loading metascraper (2019-11, outsider)
- **Change:** moved the `require('metascraper')([...8 plugins])` block from module top into the oembed handler that uses it. 1 file.
- **Found by:** boot profiling again, likely require-time (the PR names only the number).
- **Proof:** one line, "Reduces Ghost boot time from 1.47s to 1.33s on my machine." About 10%.
- **Review path:** merged in 22 hours by Kevin after allouis asked "is this good to go?"
- **Verdict:** the template for his lazy-require PRs: one heavy dependency, one call site, one before/after boot number. Small enough that nobody argues.

### TryGhost/Ghost#11679: Only run MySQL container on MySQL tests (2020-03, insider)
- **Change:** CI workflow change so the SQLite matrix legs skip the MySQL service container.
- **Found by:** reading CI timings.
- **Proof:** "saves about 50s on the SQLite tests." No log attached.
- **Review path:** self-merged in 6 minutes.
- **Verdict:** first insider PR; the body is two lines in commit-message format. Sets the house style for the next 5 years.

### TryGhost/Ghost#13608: Lazy loading routes (2021-10)
- **Change:** added `lazyUse(mountPath, () => require(...))` to Ghost's express wrapper, backed by `express-lazy-router`, so the v2, v3, and canary API apps mount on first request instead of at boot. 6 files, +28/-13.
- **Found by:** boot and memory profiling; body reasons that Admin uses only `canary`, so v2 and v3 sit in memory unused.
- **Proof:** "speeds up boot time by about 18% and reduces initial memory usage by about 6%". No harness named.
- **Review path:** self-merged next day.
- **Long tail:** `lazyUse` is still in Ghost in 2026. A May 2026 fix (#27912, `fe8acc8a4`) dealt with a `lazyUse('/gift', ...)` sub-app capturing every `/gift*` path, so the prefix-capture semantics bite later users.
- **Verdict:** structural lazy loading; the biggest single boot win in the set. A reusable helper beats scattering inline requires.

### TryGhost/Ghost#13645: Inlined package requires (2021-10)
- **Change:** moved top-level `require`s of niche packages (`@tryghost/image-transform`, `mailgun-js`, `juice`, `passport` and the Google strategy, `node-jose` plus its keystore setup, `html-to-text`, `express-hbs`) into the functions that use them. 9 files, +25/-22.
- **Found by:** require-time profiling after #13608; he cites that commit as the precursor.
- **Proof:** "boot time since 4.19.0 down ~31% and initial memory usage down by a total of ~12%" (cumulative with #13608).
- **Review path:** self-merged next morning.
- **Notable:** the body names the cost. "The concern here is that we obscure the code too much by moving random requires further into code, but the changes are small and the improvements big." That's the acknowledgment-and-response move in one sentence.
- **Verdict:** clean sweep, no follow-up fixes in his commits over the next 2 weeks.

### TryGhost/Ghost#15233: Reduced bcrypt hashing rounds during tests (2022-08)
- **Change:** `HASH_ROUNDS = 1` when `NODE_ENV` starts with `testing`, otherwise 10. 1 file, +8/-1.
- **Found by:** test profiling; he counts "nearly 300 times during the database tests".
- **Proof:** per hash, about 140ms to about 3ms. So roughly 40s of the DB test suite.
- **Review path:** self-merged in 25 minutes.
- **Regression:** `process.env.NODE_ENV.startsWith` throws when `NODE_ENV` is unset. He fixed it himself 3 days later (`ae336f19c`, "Protected against missing NODE_ENV variable"). The guard in the first version was a test-only path that only production-like environments without `NODE_ENV` would hit.
- **Verdict:** the canonical test-suite sweep. Watch the env check.

### TryGhost/Ghost#15265: Disabled members migrations in tests (2022-08)
- **Change:** gate a members migration job behind `env !== testing`.
- **Found by:** test timing; the job polls with a 500ms wait, and he counted 55 boots during E2E.
- **Proof:** arithmetic, 55 × 500ms is "over 27s of idle time".
- **Verdict:** same family as #15233: work the test DB forces on every boot because it's wiped. The proof is a count times a constant, which reviewers accept without a benchmark.

### TryGhost/Ghost#16567: Removed heavy dependency within `@tryghost/errors` (2023-04)
- **Change:** depend on `@stdlib/copy` instead of the umbrella `@stdlib/utils`, across 31 package.json files.
- **Found by:** dependency-size inspection (node_modules weight).
- **Proof:** "saves 140+MB of dependencies".
- **Verdict:** install-size win; swap an umbrella package for the one sub-package actually used.

### TryGhost/Ghost#17444: Configured `types` in tsconfig (2023-07)
- **Change:** set `types: ["node"]` (and `lib: es2022`) so `tsc` stops loading every `@types/*` package in the monorepo.
- **Found by:** build-time investigation under a DevOps issue (`TryGhost/DevOps#45`).
- **Proof:** "makes a `tsc` roughly 2x faster". The body still carries a Copilot auto-summary block he left in.
- **Verdict:** build-time sweep for any TS monorepo.

### TryGhost/Ghost#19196: Generating fallback context unnecessarily (2023-11)
- **Change:** build the 3-key `settingsCache.get` fallback object only in the branch that uses it. 1 file, +6/-11.
- **Found by:** request profiling of post rendering. He opened a second issue (Product#4217) for why `settingsCache.get` is slow at all.
- **Proof:** "10% more throughput on a post". Harness not named here; #21479 later names `wrk`.
- **Verdict:** eager evaluation of a value only one branch needs. And the seed of #21479 a year later: he flagged the root cause, shipped the cheap fix, and came back.

### TryGhost/Ghost#19364: Persistent filesystem caching for Ember builds (2023-12)
- **Change:** enable webpack 5's filesystem cache through ember-auto-import; make `yarn fix` clear nested `node_modules` where the cache lives.
- **Proof:** "speeds up a warm build by 2x (!)". No revert found.
- **Verdict:** dev-loop win. The `yarn fix` change is the cleanup hook any persistent cache needs.

### TryGhost/Ghost#20439: Lazyloaded OpenTelemetry packages (2024-06)
- **Change:** move the three `@opentelemetry/*` requires inside the enabled branch of `instrumentation.js`.
- **Found by:** noticing a boot regression from newly added instrumentation.
- **Proof:** OTel packages "increase the boot time (2x locally!)" even when disabled.
- **Verdict:** the regression-guard version of the lazy-require sweep. Feature flags that still `require` at module top cost every user. (He'd later contribute to OTel itself; see the end.)

### TryGhost/Ghost#20470: Optimized stats aggregation for Admin dashboard (2024-06)
- **Change:** replace a recursive, concat-and-clone merge with one `.reduce` in a new util, with unit tests. 2 commits: extract and test first, then optimize.
- **Found by:** a production error (`RangeError: Maximum call stack size exceeded`, Linear SLO-168) plus a profiler screenshot of the recursion chain.
- **Proof:** 1ms vs 85ms; "verified that the output is the same between the two functions" (a hand differential test).
- **Review path:** the only Ghost PR here with real review: ErisDS caught a test file missing its `-test` suffix (so it would never have run), and sagzy asked for a rename. 1h20m to merge.
- **Verdict:** the strongest-shaped Ghost PR: extract, test, then rewrite, with output equivalence checked. The reviewer catch on the filename shows why the test needs to actually run.

### TryGhost/Ghost#20669: Lazyloaded several required dependencies (2024-07)
- **Change:** 4 more inline requires (comment_count helper, ghost.js, email content generator, oembed service).
- **Proof:** "makes boot about 4% faster".
- **Verdict:** maintenance pass of the 2021 sweep; heavy requires creep back in as features land.

### TryGhost/Ghost#20907 and #20908: Tree-shaking lodash and validator in AdminX (2024-09)
- **Change:** `lodash` to `lodash-es` (one function used) in the AdminX design system; `validator` to its per-function import path from the validator docs.
- **Found by:** bundle inspection under a "faster builds" ticket (Linear DEV-20); #20907 cites a dev.to article on making lodash tree-shakable.
- **Proof:** "saves 500KB in each AdminX app"; "save 75KB".
- **Verdict:** bundle-size sweep. Same pattern as Gumroad #359 a year later.

### TryGhost/Ghost#21074: Browser tests executing incorrect Stripe CLI (2024-09)
- **Change:** 1 line in `.github/scripts/dev.js` so browser tests don't start the Stripe CLI the dev script can't authenticate.
- **Proof:** "cuts 2mins from the browser tests".
- **Verdict:** CI wall-clock; the test suite was waiting on a timeout nobody noticed.

### TryGhost/Ghost#21256: Removed duplicate `moment()` calls (2024-10)
- **Change:** `moment(moment)` to the existing moment in the sitemap generator; adds a JSDoc return type to make the type visible.
- **Proof:** "boot time 1% quicker of heavy sites".
- **Verdict:** the warm-up act for #21293, filed a week before it.

### TryGhost/Ghost#21293: URL service optimizations (2024-10)
- **Change:** 9 commits on the URL service's boot path for sites with many posts: native JS in place of `lodash.each`, `pick`, `union`; plain assignment in place of `Object.assign` in the `Resources` constructor; native `Date` in place of moment in two places; defer `_generateUrl` and a heavy `permittedAttributes` call into the branches that need them; exclude more columns from the URL service fetch.
- **Found by:** CPU flame graphs. One commit renames functions "to make it clearer in flamegraphs", and each commit names its share of boot CPU (3%, 4%, 15%, 5%, 5%, 2%).
- **Proof:** the whole body is "🏎️ 18s -> 7s CPU time" plus before and after flame graph screenshots.
- **Review path:** self-merged in 5.5 hours.
- **Verdict:** the best example of a hillclimb laid out as one commit per step, each with its own percentage. The PR body is empty because the commits carry everything, which only works where reviewers read commits, as an insider's teammates do.

### TryGhost/Ghost#21295: Optimized loading dynamic redirects (2024-10)
- **Change:** delete an array of IDs checked with `includes` on every insert (O(n²)); derive IDs from the redirect map's keys. +1/-10.
- **Proof:** "about 3x" plus before and after flame graphs.
- **Verdict:** quadratic membership check in a loader; found while profiling heavy sites the same day.

### TryGhost/Ghost#21315: Optimized `sanitize.permittedOptions` (2024-10)
- **Change:** `baseOptions.concat(...)` to array spread in 8 places on the Bookshelf model hot path.
- **Proof:** "~1.5% from boot time for sites with a lot of posts".
- **Verdict:** micro-optimization, justified only because the flame graph put it on the hot path.

### TryGhost/Ghost#21479: Optimized fetching strings from the settings cache (2024-10)
- **Change:** 9 lines in `_doGet`: return the value directly when `cacheEntry.type === 'string'` instead of `JSON.parse`-ing it.
- **Found by:** "profiling and flamegraphs" under load from `wrk`; `_doGet` took "up to 20% of the CPU time". Closes the loop on Product#4217 from #19196.
- **Proof:** "30% more requests per second" on "a trivial benchmark locally".
- **Notable:** the body says what he tried first and why he dropped it ("a smarter deserializing ... became a bit of a logical nightmare"), then ships the narrow hot path that catches 99% of calls.
- **Still there:** as of 2026-12-19 the fast path lives on in `ghost/core/shared/settings-cache/cache-manager.js`, beside a TODO asking for type-aware deserializing. Nobody did the full fix in 2 years.
- **Verdict:** highest-leverage per line in the set. JSON.parse on every settings read, hundreds of times per request.

### TryGhost/framework#181 and #182: Logging hot paths (2025-02)
- **Change:** #181 replaces lodash with native code in `GhostLogger` and `PrettyStream`; #182 replaces moment with `date-format` for the stdout timestamp, shifting by the timezone offset so output stays UTC.
- **Found by:** load testing showed stdout logging as a bottleneck at high traffic (Linear PRO-1359, ENG-2005).
- **Proof:** stdout writes about 13% faster, then about 2x. #182 notes that file logging is "mostly limited by JSON.stringify", so it states the limit.
- **Verdict:** moment and lodash removal, again on a measured hot path. #182's UTC workaround is the kind of behavioral trap a library swap hides; he names it and relies on existing tests.

### TryGhost/gscan#512: Precalculated normalized file names (2023-11)
- **Change:** compute `normalizePath` once per file when reading the theme and store it, instead of calling it tens of thousands of times inside checks. 9 files.
- **Proof:** a heavy theme's check from 5s to 1.7s.
- **Notable:** "I tried optimizing the function but it wasn't easy, so the next best step is to precalculate". Again names the path not taken.
- **Verdict:** memoize at load time. Classic.

### TryGhost/knex-migrator#248 and #265: Migration listing and integrity check (2021)
- **Change:** #248 adds `listFiles` so callers that only need migration names stop `require`-ing every migration file. #265 replaces one DB query per minor-version folder (70+) with one grouped count query.
- **Found by:** #248, boot profiling ("5% of the on-stack time during boot up"). #265 answers issue #252, which ErisDS filed about the integrity check doing a DB read and a file read per version.
- **Proof:** #265, "SQL queries from 70+ to 1". The body also says it solves "half of the problem", scoping itself honestly.
- **Verdict:** N+1 in a migration tool that runs at every boot. Query count is the cleanest proof there is.

### TryGhost/ActivityPub#72, #77, #96 and Koenig#1464: CI and image size (2024 to 2025)
- **#72:** docker-compose healthcheck interval of 300s ("5 mins lol") cut to 1s with more retries; "cuts 5 mins from CI time".
- **#77:** delete the Yarn cache after install; image 900MB smaller.
- **#96:** `bookworm-slim` base plus apt-cache cleanup; about 100MB smaller, and `dive` image efficiency to 99%. `dive` is the one tool named outright.
- **Koenig#1464:** drop `fetch-depth: 0` from checkout; "up to 35s per CI run".
- **Verdict:** each merged in 2 to 107 minutes by himself. Config one-liners with a wall-clock number.

## Gumroad (antiwork/gumroad, 2025)

### Context: how he found things
His Gumroad run starts with two instrumentation PRs that aren't in the ossperf list: #276 "Enabled `stackprof` in production" (so `rack-mini-profiler` can draw flame graphs on prod) and #323 "Updated rack-mini-profiler to v4". Both cite #234, which looks like a performance tracking issue. So every Gumroad PR below came from **production flame graphs and the mini-profiler SQL panel**, the Rails equivalent of his Ghost `--cpu-prof` and `wrk` loop. He bought the instrument first, then mined it.

His full Gumroad list (from `gh search prs`) has 39 PRs: 31 merged, 8 closed. The closed ones are the "what didn't work" record below.

### antiwork/gumroad#300: External PayPal API request on dashboard load
- **Change:** in `payout_method_details`, read `paypal_payout_email` only in the else branch after the Stripe Connect and bank account checks. The method on `user` hits the PayPal API.
- **Found by:** profiling the dashboard (issue #274; external HTTP shows up in the mini-profiler timeline).
- **Proof:** "save 500ms from dashboard load time". No trace attached.
- **Review path:** self-merged in 30 minutes; CodeRabbit and Cursor BugBot found nothing.
- **Verdict:** the same eager-evaluation bug as Ghost #19196, except the eager value was a network call.

### antiwork/gumroad#307: Duplicate context lookups across app
- **Change:** call `custom_context` once in `application.html.erb` and reuse the local. +3/-2.
- **Proof:** "~4 DB queries per page load when logged in, resulting in a ~2% win".
- **Review path:** CodeRabbit flagged a JSON-escaping issue; he replied "N/A, this is the same as before", and the bot agreed it was pre-existing. Self-merged in 34 minutes.
- **Verdict:** the diff-is-the-fence discipline: he declined to fix a pre-existing bug inside a perf PR.

### antiwork/gumroad#359: Tree-shaking for lodash
- **Change:** `import { range } from "lodash"` to `import range from "lodash/range"` in 2 components.
- **Proof:** body says "~200KB"; the commit message says "~500KB". The two disagree and nobody noticed.
- **Verdict:** the Ghost #20907 sweep ported to Gumroad's esbuild/webpack setup. The mismatched number is a small credibility leak in an otherwise sound PR.

### antiwork/gumroad#398: Products for creator analytics, with EXISTS
- **Change:** replace a `LEFT JOIN purchases ON purchases.id = (subquery LIMIT 1)` with `WHERE EXISTS (...) OR (not deleted and not archived)`. +2/-3.
- **Proof:** "makes the slowest query for the dashboard about 3x faster". No EXPLAIN attached.
- **What preceded it:** four closed attempts at the same dashboard: #326 cached products on the user model ("prevents a huge refactor until we can measure the impact"), #391 removed the subquery another way, #397 cached the relation in a proxy because each `CreatorAnalytics::Web` instance got a fresh relation that defeated Rails' query cache, and #442 restructured into a singleton wrapper. #398 is the smallest of the five, and it's the one that merged.
- **Verdict:** the best "what didn't work" story here. Caching and restructuring lost to a 2-line SQL rewrite at the query itself. The others likely closed because they bolted state onto models or refactored code he didn't own.

### antiwork/gumroad#509: Duplicate description sanitization
- **Change:** compute the sanitized description once in the head partial and pass it into `twitter_product_card`, with new specs for precedence. +18/-3.
- **Proof:** "saves around 8% CPU time per page load", from a flame graph.
- **Related:** #475 "Deduplicated calls to recalculate plaintext description" merged a week before. #622 and #683 later skip the computation entirely.
- **Verdict:** sanitize is the Rails `JSON.parse`: cheap per call, expensive by count.

### antiwork/gumroad#581: Reduced email pagination from 100 to 25
- **Change:** `PER_PAGE = 25` in `PaginatedInstallmentsPresenter` (Gumroad calls emails "installments").
- **Proof:** none measured. "this should help with performance because we have 4x less emails".
- **Review path:** Cursor BugBot claimed he edited the wrong file, because it didn't know installments are emails. Self-merged in 24 minutes. Same day he closed #580 (preload blasts) and merged #582, a revert of someone else's #565 that had produced "a couple of extremely heavy DB queries" on the scheduled emails page.
- **Verdict:** a product trade (fewer rows per page) shipped as a perf fix with no number. Only an insider gets this through. #590 did the same to payouts (3 past payments).

### antiwork/gumroad#683: Disabled computing description for Discover cards
- **Change:** pass `compute_description: false` to `ProductPresenter.card_for_web` in `DiscoverController#index`. +1. Uses the flag he added in #622.
- **Proof:** "save ~20% of the load time".
- **Review path:** Cursor BugBot posted two findings: one false (it claimed the flag was `true`), one true (the 2 `card_for_web` calls in `recommendations` still compute descriptions). Sahil Lavingia merged it 7 hours later without changes. He'd already covered recommendations' preloads in #601.
- **Verdict:** merged, but the bot's valid finding stands. Grep every call site of the knob you add.

### antiwork/gumroad#740: Several N+1 queries on customers page
- **Change:** add `:call`, `:purchase_offer_code_discount`, `:upsell_purchase` to `load_sales` includes.
- **Proof:** none in the body. The body is empty except the CodeRabbit summary. N+1s presumably came from the mini-profiler SQL count.
- **Verdict:** self-merged in 24 minutes. Fine where you have merge rights; an outsider would need the query count.

### antiwork/gumroad#765: N+1 queries from variants of products
- **Change:** add `:variant_attributes` to `load_sales`, and add a second nested chain `thumbnail_alive: { file_attachment: { blob: { variant_records: { image_attachment: :blob } } } }` beside the existing `thumbnail` chain in `LinksController#paginated_products`. Body empty.
- **Review path:** 12 days, 3 merges from main, merged by ershad. The only Gumroad PR here that someone else had to merge after a wait.
- **Later regression:** in August 2026, #7188 (`5442961a`) traced a production `Rack::Timeout` (Sentry GUMROAD-1AS, 187 events, 14 users) to a 73.3s query: `.includes([thumbnail: ..., thumbnail_alive: ...])` "an 11-way LEFT JOIN ... into the paginated relation" made pagy's `SELECT DISTINCT ... LIMIT 50` fan out for sellers with 8,000+ products. The fix paginates a lean relation and preloads thumbnails only for the 50 page rows; the query fell to 60ms. The `thumbnail` chain predates him, but #765 doubled the join. Nested `includes` that Rails turns into a JOIN on a paginated, `DISTINCT`, `LIKE '%q%'` relation is the trap.
- **Verdict:** the cautionary tale. An N+1 fix tested on a dev seed can turn into a JOIN explosion at the largest tenant. Preload after paginating, and check the generated SQL on the biggest account.

### Closed Gumroad PRs (what didn't work)
- #326, #391, #397, #442: four attempts at creator analytics before #398 (above).
- #580 "Preloaded blasts to avoid n+1 queries": closed in 80 minutes, the same morning he reverted #565 instead.
- #589 "Removed duplicate Stripe API request for instant payout eligibility": closed in 8 minutes; he'd already merged #348 caching that Stripe call.
- #599 "Optimized adult keyword detector to remove heavy regex": a Set instead of `.match?`, "about 25% faster", closed in 2 minutes. Probably a behavior change (word-set matching misses substrings and phrases the regex catches), though the PR doesn't say.

The pattern: closed PRs either added caching layers or changed matching semantics. The merged ones deleted work.

## Synthesis

### Recurring perf categories in a Node or Rails web app
1. **Boot time from eager requires.** #11337, #13608, #13645, #20439, #20669, knex-migrator#248. The flame graph shows a wide `require` subtree for a module only one route or feature uses. Fix: inline the require at the call site, or a `lazyUse` helper for whole sub-apps. Proof: boot time before/after plus memory.
2. **Redundant work per request.** Ghost #19196, #21479, framework#181/182; Gumroad #300, #307, #509, #683. Eager evaluation of values only one branch uses, the same helper called twice in a layout, `JSON.parse` or `sanitize` or `moment()` on every read. Proof: `wrk` req/s or a profiler's CPU share.
3. **N+1 and query shape.** knex-migrator#265 (70+ to 1), Gumroad #398, #740, #765. Proof: query count, or a 3x on the slowest query. Risk: preloading into a paginated relation (#765).
4. **Heavy library on the hot path.** lodash, moment, `Object.assign`, `concat` (#21256, #21293, #21315, framework#182). Only justified when the flame graph puts the call on the hot path; he never sweeps these blindly.
5. **Quadratic or repeated computation.** #21295 (array `includes` in a loop), gscan#512 (normalize the same path 10,000s of times), #20470 (recursive concat).
6. **Bundle and install size.** #16567 (140MB), #20907/#20908 (500KB, 75KB), Gumroad #359, Docker #77/#96.
7. **Test-suite and CI cost.** #15233 (bcrypt rounds), #15265 (500ms polls × 55), #11679, #21074, ActivityPub#72, Koenig#1464, #17444 (`tsc` types), #19364 (webpack cache).

### Insider (Ghost) vs outsider-ish (Gumroad) bodies
- **Ghost, 2019 outsider:** full prose, a flame graph, a Benchmark.js table, before/after boot, a friendly close. It had to argue, and it still lost on the dependency question. This is the only body in the set that reads like persuasion.
- **Ghost insider, 2020 to 2025:** the body is the commit message. Bullet list in the past tense: what the code does today, why it's slow, what changed, one number with "locally" or "on my machine". `no issue` or a Linear ref on line one. No harness, no runs, no spread. Merged by himself in minutes. Trust replaced proof.
- **Gumroad:** same bullet format, shorter, with CodeRabbit's summary appended below. Numbers are coarser (`~2%`, `~20%`, `about 3x`) and sometimes missing (#581, #740, #765). It worked because he had merge rights and was working from production profiles the team could see. It wouldn't transfer to a repo where he was a true stranger, and the #359 number mismatch and the #765 regression show what a lighter proof bar lets through.
- **Constant across both:** he names the alternative he dropped (#13645, gscan#512, #21479, #326), scopes the fix ("solves half of the problem"), and links the follow-up issue for the deeper fix (#19196 to Product#4217). Those moves carry the persuasion his numbers don't.

### Evolution to the late-2026 OTel PRs
opentelemetry-js #7353, #7354, #7355 (Nov to Dec 2026) read like a different author. Each fills the repo's template, states the mechanism in V8 terms (`Object.entries` allocates pair arrays; rolldown's `__toESM` getter "V8 can't inline" was "9.4% of samples"), and gives a pinned-core (`taskset`) benchmark with the baseline SHA (`main` at 125590ea4), alternating before and after builds, median of N, and both isolated and end-to-end numbers. They also report where nothing changed ("ESM: no change, within noise", "within run-to-run noise end to end"), test both runtime paths (Node 24 fallback and Node 26 `toHex`), and list follow-ups. Maintainers approved with one line each.

The arc: 2019 persuasive prose for strangers, then 5 years of terse insider commit bodies, then in 2026 the full outsider kit with controls and noise bounds. The diagnosis method stayed constant (profile, find the wide frame, delete the work). The proof caught up to the audience.

### Reusable sweeps for any Node or Rails app
Each needs a profile or count before and after; none is worth a PR without the number.

1. **Require-time sweep (Node).** Run `node --cpu-prof` (or `clinic flame`, or a `Module._load` timer) on boot. For every top-level `require` whose subtree is wide and whose exports one route uses, inline it or mount via a lazy router. Check: boot time and RSS before/after, 10 runs.
2. **Disabled-feature require sweep.** Grep for modules required at top level whose use sits behind a config flag (OTel, OAuth strategies, mailers). Move them inside the enabled branch. Check: boot time with the flag off.
3. **Eager-branch sweep.** Find locals computed before an `if/elsif` chain that only one branch reads, especially ones hitting the network, DB, `sanitize`, or `JSON.parse`. Move them into the branch. Check: request trace shows the call gone.
4. **Called-twice sweep.** In layouts, presenters, and helpers, find the same method called twice per render (`custom_context`, description sanitizers). Cache in a local. Check: SQL count per page in rack-mini-profiler.
5. **Hot-path library sweep.** From a `wrk` or production flame graph, list lodash, moment, `Object.assign`, `concat`, `JSON.parse` frames above 1% self time. Replace with native code only there. Check: req/s, and a differential test on outputs (as in #20470).
6. **N+1 sweep (Rails).** Enable `bullet` or the mini-profiler SQL panel on the heaviest pages; add `includes`. Then run the guard: if the relation is paginated, `DISTINCT`, or filtered with `LIKE`, `preload` after the page query instead (#765 to #7188). Check: query count and `EXPLAIN` on the largest tenant.
7. **Per-item query sweep.** Find loops issuing one query per folder, version, or record (knex-migrator#265). Replace with one `GROUP BY`. Check: query count.
8. **Tree-shaking sweep.** Grep `from "lodash"`, `from 'validator'`, `moment` in frontend code; switch to per-function or `-es` imports. Check: bundle analyzer size per entry.
9. **Test-env cost sweep.** Profile the test suite for bcrypt or argon2 rounds, sleeps, polling waits, background jobs that run on every boot, and real external API calls. Gate on test env, guarding a missing `NODE_ENV` (#15233's follow-up). Check: suite wall time.
10. **CI config sweep.** `fetch-depth: 0`, service containers on legs that don't use them, healthcheck intervals, dev scripts starting tools tests don't need, missing `types` in tsconfig, missing persistent build caches. Check: job wall time from two CI runs each.
11. **Image-size sweep.** `dive` the Dockerfile; slim base, delete package-manager caches in the same layer. Check: image size and `dive` efficiency.
