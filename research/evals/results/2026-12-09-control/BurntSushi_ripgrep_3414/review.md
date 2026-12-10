Important: 3, Nit: 4, Pre-existing: 0

I wouldn't merge this as it stands. The encoder math checks out (I traced offsets 0, 1, 2 and the 264-alternative bound), but the flag's interaction with the rest of the CLI and the tests both have gaps.

## Important

**1. A new flag with no linked issue or prior discussion.**
`.github/ISSUE_TEMPLATE/feature_request.md:19-20` sends exactly one kind of feature straight to a PR: "If you're requesting the addition or change of default file types, please open a PR. We can discuss it there if necessary." Every other feature goes through the template, which asks for "the behavior you want and the motivation" first. This PR adds 2 public flags plus 2 negations, and the body links no issue. In ripgrep a new flag is a permanent compatibility promise, so this is the most likely reason it gets closed. The fix is to open the feature request (the body's `coredns` example is a good start), link it, and expect a "should this exist at all" conversation before the code gets reviewed.

**2. `--base64` forces `fixed_strings` but lets the other matcher-shaping flags through unchanged.**
`crates/core/flags/hiargs.rs:149-160` overrides only `fixed_strings`. `case` and `boundary` still reach `matcher_rust` (`hiargs.rs:485-495`) and `matcher_pcre2` (`hiargs.rs:433-443`) untouched. Concrete cases:
- `-i` (or `--ignore-case` in a `RIPGREP_CONFIG_PATH` file) makes the base64 alternatives match case-insensitively. Base64 is case-sensitive, so `rg -i --base64 admin` reports blobs that don't decode to `admin`, and nothing warns the user.
- `-w` wraps each literal in word boundaries. The encoded literal sits inside a run of `[A-Za-z0-9]`, so `rg -w --base64 admin` matches almost nothing.
- `-x` needs the whole line to equal one partial encoding, which is the same kind of failure.

The `doc_long` says combining these flags "is usually not meaningful". If the combination is meaningless, the code should make it so: either force `CaseMode::Sensitive` and clear `boundary` when base64 is on, or reject the combination. Because `fixed_strings` is already implied, implying case sensitivity too is the consistent choice.

**3. The tests don't cover the wiring, and they never check what must not match.**
- Every new test calls `pattern_literals` or `parse_low_raw` directly. Nothing runs `rg --base64` end to end, although `tests/feature.rs` is where this repo tests flags (67 `rgtest!` cases). Suppose a refactor drops the `true` at `hiargs.rs:158`. The standard-alphabet literals contain `+` and `/`, so they'd be parsed as regex: `+` becomes a quantifier and the search silently misses matches. No test fails in that case. One `rgtest!` that searches a file holding `YWRtaW4` (and a `+`-bearing variant) with `--base64` covers it.
- `matches_every_alignment` (`crates/core/base64.rs`, the last test) only asserts presence. Suppose a regression trims one extra trailing char, or returns 1-char literals. Every assertion still passes, because shorter literals match more. Pair it with at least one absence case, for example: the literals for `b"foo"` must not match `encode(table, b"fop")` at offset 0.

## Nits

- **The man page says "regex", but the code builds literals.** `defs.rs` `Base64::doc_long` says the pattern "is transformed into a regex" and "The generated regex enumerates every such alignment". `Base64Url::doc_long` says "how the rewritten regex is built". The implementation emits fixed strings (`base64.rs` module doc, `expand_patterns`). Say "literals" in all 3 places.
- **One `doc_long` line runs past 79 columns.** In `Base64::doc_long`, the line "using the standard alphabet defined in RFC 4648 (with \fB+\fP and \fB/\fP). This is useful for searching for" is about 110 characters. Every neighboring `doc_long` in `defs.rs` wraps at 79.
- **Em dashes in doc comments:** `base64.rs` (`Alphabet` variants, "RFC 4648 Section 4 — uses `+/`") and `lowargs.rs` (`Base64Mode` docs). Nothing else in `crates/core/flags/` uses them. They read as generated text.
- **The module doc describes another crate's internals.** It mentions `Hir::alternation` of `Hir::literal`. That's how `grep-regex` happens to build fixed strings today, and it's outside this module's contract. `expand_patterns`'s doc repeats the same thing.

## Lean

- **2 enums with 1 job.** `Base64Mode { Off, Standard, UrlSafe }` (`lowargs.rs`) exists only to map onto `Option<base64::Alphabet>` through `Base64Mode::alphabet()`. `LowArgs` already stores optional modes as `Option<_>`: `boundary: Option<BoundaryMode>` sits 2 lines below the new field. Storing `base64: Option<crate::base64::Alphabet>` deletes `Base64Mode`, its `Default` derive, and `alphabet()` (about 25 lines). The `match` in `hiargs.rs` then reads `match low.base64`.
- **`aligned_encoding_is_a_literal` is redundant.** `matches_every_alignment` already covers `b"foo"` with an empty prefix and suffix, which is exactly this case. The `any(..)` check is also the loose-assertion shape. Deleting it saves 7 lines.
- **The encoder copy is fine to keep.** `crates/printer/src/jsont.rs:231` is private to `grep-printer`, so sharing it would mean adding public API to a published crate. The body already explains why it was copied.

Lean: -32 lines possible

---

**The lens behind finding 2 (implicit state machines, lens 2).** `--base64` turns the matcher into a different mode, "literal base64 alternatives", and that mode has an invariant: case-sensitive, no boundaries, fixed strings. The PR enforces 1 of the 3 at one site and puts the other 2 in prose. `hiargs.rs` already resolves modes the same way, deriving final values from several low args before it builds the matcher. Smart case is the precedent, since it's resolved into `CaseMode` before `matcher_rust` ever sees it. The same pattern also shows up when one flag must disable another (`--pcre2` vs. `--engine`), and that's another place prose warnings tend to stand in for a code rule.

To check yourself

Background: an **invariant** is a fact that holds whenever code can observe the state. Here the intended one is "when base64 mode is on, the matcher sees literals, compared case-sensitively, with no boundary wrapping." A **test oracle** is whatever tells a test the right answer without trusting the code under test.

Where to look: `hiargs.rs:149-160`, where `fixed_strings` is computed. Then follow `self.case` into `matcher_rust` at `hiargs.rs:485`.

Suppose the contributor fixes finding 2 by adding a `CaseMode::Sensitive` override next to the `fixed_strings` override. Which single `rgtest!` input would fail before that fix and pass after it?

Hint: you want a haystack line that matches only when case is ignored. Pick a base64 string for `admin`, then change the case of one character.
