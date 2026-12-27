# Sweeps: find-and-replace by meaning

A sweep is one prompt that finds every instance of a pattern and rewrites each one. Steve Ruiz posted the best-known one on 2026-10-31: "find all of the implicit state machines in my app" ([post](https://x.com/steveruizok/status/2116552016218710389)). Georgios Konstantopoulos quotes a longer version and credits Ruiz as the original: "find all implicit state machines in my code, encode all correct states in the typesystem, and eliminate bug categories at compile time." He calls these superpowered find-and-replace prompts ([Effective Swarm Riding for Engineers](https://www.paradigm.xyz/writing/swarms), 2026-11-20). A plain grep can't find their targets because the pattern lives in what the code means. An agent can, which makes fixing the whole class nearly as cheap as fixing the instance you noticed.

Phase 3 runs a sweep when its trigger shows up in the change. The review loop runs one whenever an Important finding names a bug class (SKILL.md, "Review rounds"). Every sweep that runs goes in the ledger, so the user can reuse the prompt elsewhere.

## The fence

In someone else's repo, a sweep rewrites only lines inside your diff. Every instance outside it goes in `sweeps.md` as `path:line`. Phase 5 may mention them in one sentence of the body: "The same pattern shows up in 4 other places; happy to send those separately." Never widen the diff to finish a sweep. A repo-wide sweep is a second PR, and only after a maintainer asks for one (`defaults.md`, "Scope of a contribution"). An open tracking issue that asks for this kind of fix counts as asking. Then each further instance is its own PR, one package or module at a time, and its body opens by citing the merged first one. In open-telemetry/opentelemetry-js, 4 `Object.entries` PRs and 2 named-import PRs went this way under maintainer issue #6100. The repeats merged in 57 minutes to 7 days, because the reviewer had approved the argument once already (`research/ossperf.md`).

The house rules still come first. If the module models state with optional fields, or the repo builds its regexes inline, follow it (`defaults.md`, "Where this conflicts with a repo"). A sweep that would make your code foreign gets listed and goes unapplied.

## Prompt shape

A sweep prompt that works names 4 things:

1. **The pattern,** precise enough that two agents would flag the same lines.
2. **The replacement,** in the repo's own idiom.
3. **The scope:** a directory, a module, or the diff.
4. **The check that says it's done:** a compile error, a differential run, a benchmark number, a query count.

The check matters most. "Optimize X" has no finish line, while "make X 10x faster, measured by `<bench>`" gives the agent a number to climb toward and a point to stop. An agent can grade its own sweep against a check, so leave it running unattended. When the check is a number, the sweep is a hillclimb: run it step by step per `proof.md`, "Hillclimbing."

## The codemod stage

Before the agent rewrites anything, try to write the pattern as a codemod: a structural rule a tool runs the same way every time. Will Larson's order for a migration applies ([Migrations](https://lethain.com/migrations/), 2018): a script sweeps the easy cases, then the long tail gets done by hand. Here the agent works that tail. The rule gives the sweep 3 things a prompt can't:

- **A census.** The rule's match count on the base is the number of instances. Two agents can flag different lines; a rule flags the same ones every run.
- **A finish line.** Rerun the rule on HEAD and it lists what's left. Inside the diff, that list is empty, or each remaining match is named with why it stays.
- **Something to hand back.** The user gets a 15-line rule they can rerun after a rebase or on the next repo, beside the prompt.

Run it in this order:

1. **Pick the tool** by the laziness ladder (`lean.md`). The repo's own fixer comes first: a Ruff or Clippy rule with a fix, `gofmt -r`, an oxlint or eslint autofix, a codemod script the repo ships. Next comes ast-grep, run pinned without installing: `uvx --from ast-grep-cli==0.51.3 ast-grep`. A literal fact needs only `rg -F`. Never add a codemod tool or rule file to someone else's repo.
2. **Write the rule** to `$LEDGER/codemods/<sweep name>.yml`. Give it a `fix:` only when every match takes the same rewrite; otherwise the rule only finds, and the agent rewrites each match.
3. **Count on the base,** then check the rule against the text form (`rg` for the same calls). Each one misses things the other catches, and reading the difference shows whether the rule means what the prompt means. Read the odd matches, not only the first few.
4. **Rewrite inside the fence.** In someone else's repo, apply the rule only to matches on lines the diff already changes, and list the rest as `Outside`. In a repo the user owns, the scope the user named is the fence.
5. **Hand the long tail to the agent:** instances the rule can't express, and matches the rule caught that should stay. Each one gets a reason in the record.
6. **Rerun on HEAD** and record both counts.

Some patterns live only in meaning: an implicit state machine, or awaits whose independence takes data flow to prove. Their entries say `Codemod: none`, and the prompt is the matcher. A rule that finds candidates still earns its place there, run find-only for the census, with the agent judging each match.

In a repo the user owns, the rule can also stop the bleeding: run it as a lint in CI, so new code can't add the pattern back. That lint is its own PR. Elsewhere, mention it only after a maintainer asks for the sweep.

Measured on black at `1190eeb` (2026-12-07), for the constant-work entry: the ast-grep rule in that entry found 24 regex literals built inside functions under `src/`. `rg` for the same calls found 22. It missed 4, a multi-line string and 3 single-quoted ones, and it included 2 module-level compiles that are already hoisted. A control rule with the wrong constraint found 3, so the count can move. CPython 3.13 caches the last 512 patterns, so each hoist saves a cache lookup: 232 ns per inline `re.match` against 110 ns precompiled, on an M-series Mac. The census says where to look. Whether 24 hoists ship is still the check's call.

## The catalog

Each entry gives the trigger phase 3 watches for, then the prompt with the parts to fill in, then the codemod, then the check.

Each heading is also a handle. "Run the whole-rows sweep on `src/db`" is a complete prompt: find the entry, fill in the scope, and use its check. Konstantopoulos's prompts work the same way, packing a style guide into "using TigerStyle." The user's own prompts depend on these names, so an entry keeps its name once it's in the catalog.

### Implicit state machines

- **Trigger:** two or more booleans or optionals that change together, or code that checks one flag before trusting another field.
- **Prompt:** "Find every implicit state machine in `<scope>`: flags and optional fields that change together. Encode the legal states as one sum type so the illegal combinations stop compiling, and match every variant without a catch-all."
- **Codemod:** none. Which fields change together shows only across the functions that write them.
- **Check:** a type test that fails to compile on the base for an illegal state (`proof.md`, "Type tests"), and an exhaustive match the compiler enforces.

### Whole rows for a few fields

- **Trigger:** a query, ORM call, or API fetch that loads a whole row, document, or object, then reads 1 or 2 fields of it.
- **Prompt:** "Find every place in `<scope>` that loads a whole row from the database just to read a couple of fields, and select only the fields it uses."
- **Codemod:** find-only, on the repo's whole-row form (`SELECT *`, an ORM `get` with no field list, a fetch of the full object). Which fields each caller reads takes the agent.
- **Check:** the query log or the selected column list on base and HEAD, plus the existing tests for each caller.

### Sequential awaits that don't depend on each other

- **Trigger:** 2 or more awaits in a row where no later call uses an earlier result.
- **Prompt:** "Find every run of sequential awaits in `<scope>` whose calls don't depend on each other, and run them concurrently (`Promise.all`, `tokio::join!`, `asyncio.gather`, `errgroup`)."
- **Codemod:** find-only, on 2 `await` statements in a row in one block (ast-grep's `follows`). Whether the second uses the first takes the agent.
- **Check:** timing on base and HEAD per `proof.md`, "Performance". Read each call's error and ordering behavior first: concurrent calls fail together, can hit a rate limit together, and can finish out of order.

### Constant work rebuilt on every call

- **Trigger:** a regex, formatter, collator, or lookup table built from constant input inside a function or loop.
- **Prompt:** "Find every regex, formatter, or lookup table in `<scope>` built from a constant inside a function or loop, and build it once at module scope."
- **Codemod:** find-only, since the hoisted name and its place take judgment. The Python rule measured above:

  ```yaml
  id: regex-literal-per-call
  language: python
  rule:
    pattern: re.$FN($PAT $$$REST)
    inside: { kind: function_definition, stopBy: end }
  constraints:
    FN: { regex: ^(compile|match|search|fullmatch|sub|split|findall|finditer)$ }
    PAT: { kind: string }
  ```
- **Check:** the repo's benchmark on the path. `lean.md` asks for a number, so a hoist with no measurable change doesn't ship on its own merits.

### Allocation on a JS hot path

- **Trigger:** a function a profile shows on the hot path that builds throwaway arrays or objects per call: `Object.entries` in a loop, `Array.from` over an iterator, rest parameters forwarded with spread, `[seconds, nanos]` time tuples, a `WeakSet` that tracks one flag.
- **Prompt:** "Find every per-call allocation in `<hot function>` that the result doesn't need, and replace each with the non-allocating form: an index loop over `Object.keys`, a plain loop instead of `Array.from`, `arguments` or fixed parameters instead of rest and spread, a number delta from `performance.now()`, a local boolean. Keep iteration order and `this` exactly as they were."
- **Codemod:** find-only. ast-grep matches `for (const [$K, $V] of Object.entries($O)) $BODY` and `Array.from($X)`. Whether a match sits on a hot path takes the profile.
- **Check:** `perf stat` retired instructions per operation on a pinned core, base against HEAD (`proof.md`, "Performance"), plus tests that pass on both. Replacing rest and spread can drop `this`: opentelemetry-js #7468 shipped that bug, and only a bot reviewer caught it.

### Namespace imports compiled to getters

- **Trigger:** `import * as x from '<package>'` in a TypeScript or ESM file that a bundler also emits as CommonJS.
- **Prompt:** "Find every namespace import in `<scope>` whose CommonJS build wraps it in an interop helper (`__toESM`, `__importStar`), and switch it to named imports."
- **Codemod:** find-only, `import * as $N from $S`; then read the emitted CJS for a getter-backed wrapper before rewriting.
- **Check:** CommonJS and ESM measured separately, since only CJS should move. In opentelemetry-js #7355, rolldown's getter was 9.4% of samples, and `startSpan` plus `end` ran 85% faster.

### Generic path for the common case

- **Trigger:** a validator, sanitizer, or copier that runs its general algorithm on input that is almost always a primitive or plain ASCII, or calls a builtin the input can't need (`decodeURIComponent` on text with no `%`).
- **Prompt:** "Find every generic routine in `<hot path>` that handles its most common input the slow way. Add a fast path that returns the same result for that input, checked first, and leave everything else on the old path."
- **Codemod:** none. Which input is common shows only in a profile or real traffic.
- **Check:** a differential run of the old and new routine over generated inputs that mix common and rare cases (`proof.md`, "Differential runs"), and a benchmark scoped to the inputs the fast path covers, with the rest shown flat. lz4 #2311 claims its gain only for inputs under 13 bytes and shows larger inputs unchanged. Then 2 more:
  - **Exits:** list every condition that sends a caller back to the old path, and give each a test: a proxy, an overridden iterator, an array resized mid-loop, a non-ASCII byte. When the engine only takes the fast path in optimized code, warm it up in a loop first, or the test runs the old path.
  - **Ownership:** when the fast path skips a copy, list who can still write to the shared memory, and test a write after the call. undici#6473 returned a caller's chunk where `Buffer.concat` used to copy it, so `Cache#put` needed its own copy.

### Work done for a rare reader

- **Trigger:** a hot constructor or loop that prepares something only an error, a debug view, or an unusual caller reads: a message label per element, an inspect-only object, a second copy of a name for its original casing.
- **Prompt:** "Find every value `<hot function>` builds that its common caller never reads. Name the reader of each one, and build it when that reader asks. Keep what the reader sees exactly as it was."
- **Codemod:** find-only. Template literals passed as arguments inside a loop are the usual tell; who reads the value takes tracing.
- **Check:** the repo's benchmark on the common path, a second row for the rare reader (it usually gets slower, so say by how much), and a test that pins the reader's exact output on base and HEAD. node#68635 builds its `URLContext` only for `util.inspect` with `showHidden`, and pins the inspected fields (`research/nodeperf.md`).

### CI work repeated or serialized

- **Trigger:** a slow workflow run, a lint or typecheck step inside an OS x version matrix, "using 1 worker" in a test log, `push` and `pull_request` both firing on one branch, or the slowest tests taking exactly a sleep's length.
- **Prompt:** "Read the per-step timings of `<run URL>`. Find the job everything waits on, then find work in it that runs more than once or on fewer cores than the runner has: lint per matrix cell, single-worker test runners, duplicate triggers, sleeps in replayed fixtures, a coverage tracer slower than the version allows, caches saved where the consumer can't restore them. Fix one per PR."
- **Codemod:** find-only, `rg` over `.github/workflows` and test configs for `workers: 1`, `fetch-depth: 0`, `--flake8`, and lint steps under `matrix:`.
- **Check:** wall time of the critical-path job on 2 hosted runs before and after, plus the test count and coverage unchanged. For parallel test runners, N repeated green runs. Skiffr #296 changed Playwright from 1 worker to 4 and cut e2e from 7m12s to 2m32s.

### Eager imports of rarely used modules

- **Trigger:** a server or CLI whose boot profile shows a wide `require` or import subtree for a module only one route, command, or disabled feature uses.
- **Prompt:** "Find every top-level import in `<entry point>` whose module only `<one route, command, or flag-gated feature>` uses, and load it where it's used."
- **Codemod:** none. Which modules a route uses takes reading the call sites.
- **Check:** boot time and resident memory, 10 alternated runs each, with the feature off and on. Ghost #13645 cut boot time 31% this way. Ghost #10758 shows the limit: its native dependency broke installs and was reverted 5 days later.

### Unbounded loops, queues, and retries

- **Trigger:** a loop over external data, a retry, a queue, or recursion with no fixed limit.
- **Prompt:** "Find every loop over external data, retry, queue, and recursion in `<scope>`. State each one's maximum, and make passing it an error."
- **Codemod:** find-only, on `while True`, `loop {}`, `for {}`, and retry helpers called without a limit argument. Whether a loop already has a bound in its body takes the agent.
- **Check:** a test that feeds one input past the limit and asserts the exact error. From TigerStyle's "put a limit on everything" (`defaults.md`, "Error handling").

### One fact stated in many places

- **Trigger:** the change edits a number, default, version, or limit that docs, tests, or UI copy repeat.
- **Prompt:** "Find every place in `<scope>` that states `<the fact>`. Check each against `<the source of truth>`, fix the stale ones, and derive the copy from the source wherever the code can."
- **Codemod:** `rg -F '<the old value>'` is the census, and `rg -F` again on HEAD is the check.
- **Check:** a grep for the old value on HEAD that returns only the lines meant to keep it, with each one named.

### Differential gap-closing

- **Trigger:** a port, rewrite, or speedup.
- **Prompt:** "Differentially test `<new>` against `<old or reference>` over seeded, generated inputs, and close every gap."
- **Codemod:** none. The differential run finds the gaps.
- **Check:** the differential run itself (`proof.md`, "Differential runs"), with the input count and seed.

### Callers that drop a check's required flag

- **Trigger:** the change adds a flag or mode to a check, differential, or recorder that some comparisons need, or a check reports every input as different at once.
- **Prompt:** "Find every place in `<scope>` that runs or teaches `<the check>`: scripts, CI, docs, code comments, controls. Sort each by whether its inputs differ in `<the dimension the flag handles>`. Every caller in that group passes `<the flag>`; callers whose inputs share it don't need it. Then make the check record the flag and that dimension, and refuse a comparison that needs the flag and lacks it."
- **Codemod:** find-only, `rg` for the check's name across scripts, CI, and docs. Sorting callers by their inputs takes the agent.
- **Check:** a test that runs the check on inputs that differ without the flag and asserts the refusal, plus a planted control that removes the refusal and is caught. On aadhar.sh (2026-11-28), `check-minify-diff.ts record` without `--classes` read a minifier pick as 80 of 80 pages changed, since the build mints class names from the shipped scripts. With the flag it read 4 of 80, none from the pick, and gotcha 123 now refuses the plain comparison.

### Unions flattened at a boundary

- **Trigger:** a value typed as a union or a multi-value status crosses a call, a payload, or a template argument as a boolean, or with one of its fields dropped.
- **Prompt:** "Find every place in `<scope>` where a union or status value gets passed on as a boolean or with fields left off: function arguments, response payloads, template parameters. Pass the value itself, and switch on it exhaustively where it's rendered or decided. When several callers now share that switch, give each one only the data its own permission allows."
- **Check:** a test that drives each variant through the real path and asserts its exact output, and fails on the base for at least one variant. On aadhar.sh (2026-12-01), cal passed a five-value booking status to its approve page as `already: true`, so approving an expired request said "you've already approved this booking" (oddharsh/site#1976). The /lens Tools pane dropped `gated` from a door marked `{unreadable: true, gated: true}`, so it said a server that answered 401 "never reached a server" (oddharsh/site#1977). Review of the first fix caught the shared switch handing a decline link the signed cancel URL that only the approve link should carry, which is why the prompt's last sentence is there.

### One file read by many loaders

- **Trigger:** the change touches code that fetches or parses a file, record, or config that other modules also load on their own.
- **Prompt:** "Find every place in `<scope>` that loads `<the file>`, and list how each one parses it and what it does when the load fails. Replace them with one loader that parses once and fails one stated way, and have every caller import it."
- **Check:** a grep for the file's path on HEAD that returns only the one loader, plus a test that feeds the loader a broken file and asserts its one failure. On aadhar.sh (2026-11-30), 5 Worker modules fetched `/writing/posts.json` on their own. One typed it by assignment with no parse, and 3 swallowed a failed read in an empty catch, so a broken asset read as "no posts."

## Recording

Phase 3 appends one entry to `$LEDGER/sweeps.md` per sweep it runs:

```markdown
- Sweep: <catalog name, or NEW: a short name>
  Trigger: <what showed up, path:line>
  Prompt: <the prompt as run, with the scope and the check filled in>
  Codemod: <tool and version, and $LEDGER/codemods/<name>.yml; or none, and why>
  Matches: <n> on the base, <n> on HEAD (each left on HEAD: path:line, why it stays)
  Inside the diff: <n> rewritten (path:line, ...)
  Outside: <n> listed (path:line, ...)
  Check: <command> -> <result>
```

When a change shows a bug class the catalog doesn't name, run it anyway and mark it `NEW`. Those entries are how the catalog grows.

## Handing them back

When the job ends, whether it's posted, stopped, or parked, show the user each entry in `sweeps.md` as a prompt they can paste. Give the filled-in prompt, its codemod rule when there is one, what it found, and the check that proved it. Then name the entries marked `NEW`, and offer to add each one to this catalog with its trigger, codemod, and check. The user gets the reusable prompt, and the next job gets the trigger.
