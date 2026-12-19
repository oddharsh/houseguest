# What houseguest can take from Rattle

[anthropics/rattle](https://github.com/anthropics/rattle) is a Rust-like language whose functions carry `requires` and `ensures` contracts, proved down to the x86 bytes of the executable. AI agents wrote most of it. It's the clearest public example so far of a codebase built for a world where models write the code and people judge the claims.

Houseguest has the same split on a smaller scale: agents write the fix, scripts and isolated agents judge it, and a person signs what goes out. This page lists what Rattle does, what it shows, and which ideas transfer. Read on 2026-12-18, at commit `3237c14`.

## The repo at a glance

- **Size.** 59,151 files: about 1.4M lines of Rattle, 1.3M of Rust, 108K of Lean, plus AnTT (the proof language), whose library includes a translation of nearly all of Mathlib.
- **Three artifacts.** `rattle/` (compiler, program logic, standard library), `antt/` (a cubical type theory and proof checker), `x86-model/` (a formal model of x86 and Linux that boots Linux and runs GCC, Python and Doom).
- **Self-hosted.** The compiler is written in Rattle. A small compiler written in AnTT builds it first, then it rebuilds itself until two O3 builds match byte for byte.
- **Built for agents.** `AGENTS.md` is a 642-byte routing table to two skills. The skills budget the reader's context in tokens ("Read `rattle/docs/GUIDE.md` once (5,000 tokens)") and say "Search the long documents by heading, and don't read them whole."

## The commit history is one commit

`git log` has a single entry: "Initial release," Sujay Jayakar, 2026-12-17. The branch has no other refs. So the history you'd read in a normal repo was squashed away, and the project kept its history somewhere else: in `antt/docs/soundness-record.md`, a dated table of every fault that attacks found.

That record is the changelog that matters. What it shows:

| Layer | Sep | Oct | Nov | Dec | False statements accepted |
|---|---|---|---|---|---|
| Kernel admissions | 3 | 0 | 1 | | 1 |
| New kernel | | | | 5 | 4 (closed proofs of false) |
| Cache | 0 | 14 | 53 | 61 | 21 |
| Elaborator | 10 | 10 | 141 | 144 | 4 |
| New elaborator | | | | 139 | 1 |

- **Whole layers were rewritten weeks before release.** AI agents wrote the current kernel and elaborator in December 2026. The tactics were replaced on Dec 15, two days before the release. The new kernel was attacked "for one morning."
- **Agents found nearly every bug.** "Nearly all rows were found by AI agents that attacked or read the code, on made-up text." The find rate climbs with the attack effort (10 elaborator faults in October, 141 in November), which measures the search more than the code.
- **The cache was the weakest part.** Over half the false statements AnTT ever accepted came through its cache: stale files, races, hash collisions. The hard math held up better than the plumbing around it.
- **The record says what isn't known.** "Every search has found something, so expect more." It also keeps a "Fair / Unfair" list of comparisons to other provers: "antt has had fewer bugs" is marked unfair, because it's three months against years.

The lesson for houseguest: when agents can rewrite a kernel in a week, the record worth keeping is what was attacked, what broke, and what's still open, as data.

## The language and its semantics

**Contracts are the review surface; proofs are untrusted.** The threat model's first line: "you can trust a program without reading its proofs, even if their author is careless or looking for a shortcut." A person reviews `requires`, `ensures` and the specs they import. The borrow checker and the proof generator aren't trusted, because the AnTT kernel rechecks their output. Generators can be as sloppy as they like; the checker is small and fixed.

**The guarantee stops at a named layer.** Semantics are defined on MIR, the compiler's intermediate form, not on surface syntax. The front end that lowers source to MIR is trusted and admitted to be buggy: "it silently miscompiles some programs," and a proof then describes the MIR it produced. The docs list every trusted piece (kernel, front end, machine model, driver, Bazel, SHA-256) instead of claiming end-to-end.

**Every weakening of a verdict is printed, never silent.** A check that rests on an axiom reports `accepted:with-axioms`, never `accepted`. One with holes reports `accepted:with-holes`. An axiom the project file doesn't name is refused. Foreign functions' contracts become axioms written to `NAME.verdict.axioms`. The ledger's phrase for this: nobody is left untold.

**The skill forbids gaming the checker.** "Never get a pass by weakening a contract, strengthening a `requires`, or adding `proved = False`, `unproved` or `axioms`, unless you were asked to. If a claim can't be proved, say which goal is open and why." And: "A contract can be too weak and still prove... break the body on purpose and check that the build refuses it."

**Claims carry how they're known.** The soundness ledger tags statements as `run`, `argued`, `read, not tested`, `argued, ours` or `expected, unproved`. Invariants come with the test that holds them and a "To back it out" paragraph. Guards are shown to be load-bearing by removing them: "with the `vproj` rule's check removed, three false equations are ADMITTED." Test suites are scored by planted faults: the new kernel's tests caught 4,710 of 7,081.

**Errors are a lookup table for agents.** `skills/rattle/references/errors.md` is one table, `Seen | Cause | Write`, sorted by frequency, with the message's plain words so an agent can grep it. It even has a row for the scariest case: "no error, and a verdict for wrong code."

**The skills set the agent's expectations in numbers.** "Open goals are normal... expect twenty runs or more." "Under a time limit, read the clock with `date` instead of guessing."

## What already matches houseguest

- Untrusted writer, trusted judge: houseguest's write phases don't grade themselves, and `next.sh` and the gate decide.
- "Break the body on purpose": `prove.sh` reverts each hunk alone and checks the test notices.
- Naming the boundary: the PR's limits sentence comes from the ledger (`pr-copy.md`, move 6).
- Plain, agent-first docs. Rattle's skills and threat model use no em dashes and short declarative sentences, close to houseguest's own rules. (The soundness ledger is the exception: 13,000 words with 69 em dashes, and much harder to read.)

## What could transfer

| Rattle's idea | Where it would go in houseguest | Cost |
|---|---|---|
| A weakened verdict is labeled, never silent (`accepted:with-axioms`) | Done in #91: `HOUSEGUEST_SKIP=1` used to exit 0 in `hooks/gate.sh` with no trace. Now it writes what it skipped to `skipped.md`, and `pr-copy.md`'s limits sentence has to name it | Small: one ledger line and one `pr-copy` rule |
| Tag claims `run`, `argued` or `read` | Done in #91 for the finding check: each verdict carries `Basis: run`, `read` or `argued`, and an `argued` CONFIRMED goes to the user instead of costing a round. The maintainer review tags each finding the same way, and an Important finding it tags `argued` now goes to the user without a finding check. `run.sh score` splits hits and clean-PR noise by that tag, which is how to tell whether the routing cost true findings. Not yet rescored: `research/evals/run.sh checkeval` needs GitHub access to other repos | Small: prompt change, rescored with `research/evals/run.sh`
| Show a guard is load-bearing by removing it | Done in #91: `tests/controls.sh` switches off each of the 41 refusals in `next.sh` in turn and runs `tests/gate.sh`. At first only 8 of the 41 made a test fail. 32 control cases later, 40 do, and the last is argued harmless, with the run that shows it | Medium |
| Score tests by planted faults | Done in #91: `prove.sh` swaps one operator at a time on each line the fix adds (`<` for `<=`, `&&` for `||`, `+` for `-`), runs the test, and writes `MUTANTS: caught/planted` with each survivor. It reports and never fails, since some swaps change nothing | Small |
| `Seen / Cause / Write` error table | Done in #91: `references/errors.md` has a `Seen \| Cause \| Do` row for each of the 49 refusals `next.sh` and the gate print, and `tests/errors.sh` fails when a new one has no row | Small |
| A dated record of attacks, kept as data | Done in #91: `practice.sh --by-month` counts, per month, what each phase caught (recon stops, code and text findings, refuted findings) and what got past them (planted faults the test missed, skipped checks, the user's own catches). It reads the ledgers already on disk, so it needs no new log. Maintainers' catches still need GitHub (`outcomes.sh`) | Small: one flag on a script that already finds every ledger |

## What doesn't transfer

- **Proof.** Houseguest's strongest evidence is a red-green test on one machine. Rattle's checker gives a yes that holds for every input. A PR can't borrow that, so houseguest shouldn't borrow its vocabulary ("verified," "proved") either.
- **Squashing history.** Rattle ships as a research preview that accepts no contributions, so one squashed commit costs nothing. Houseguest's whole job is landing in repos where reviewers read the log. One concern per commit still wins there.
- **Agents with no person at the end.** Rattle's agents write and attack the code, and people review the contracts. Houseguest keeps the outward step for a person, for the reasons in `software-factories.md`.
