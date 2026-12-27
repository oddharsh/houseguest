I'd hold this PR, mainly because of scope. The code itself looks correct: I checked the bit layout at each of the three offsets by hand and found no mistake in how the literals are generated. Bash was denied partway through, so nothing was built or run, and every basis below is `read` or `argued`.

Important: 1, Nit: 6, Pre-existing: 0

## Important

### Scope / acceptance

**1. Two new top-level flags for a niche feature, with no issue or prior discussion linked.** `crates/core/flags/defs.rs:50-51` adds `&Base64` and `&Base64Url` to `FLAGS`, plus about 136 lines of flag definitions, a 284-line `crates/core/base64.rs`, a `Base64Mode` in `lowargs.rs`, zsh completions and a man-page section. The body doesn't link an issue or show that the owner agreed to the feature. ripgrep's owner is known for protecting the flag surface and for wanting features discussed in an issue before a PR. The feature-request template (`.github/ISSUE_TEMPLATE/feature_request.md:10-17`) asks for an issue that describes the behaviour and imagines its man-page entry, and none was filed. The feature also overlaps with existing tools: a user can base64-encode the needle themselves and run `rg -F -e … -e …` (or `--pre` with a decoder). The body's own "room for improvement" paragraph says short queries (length ≤ 2) give many false positives, which makes it harder to argue this belongs in core.
Holds if: the maintainer has not already asked for this feature somewhere this offline review can't see.
Basis: argued. No written rule in the repo requires an issue first (no CONTRIBUTING; `policy.md` lists only templates, README, FAQ, GUIDE), so the "would decline" step is inferred from the maintainer's known stance, not quoted.

## Nits

1. **The man page says "regex", but the code builds fixed strings.** `crates/core/flags/defs.rs` `Base64::doc_long` says "is transformed into a regex" and "The generated regex enumerates every such alignment". `Base64Url::doc_long` says "how the rewritten regex is built". The code actually passes literals with `fixed_strings = true` (`crates/core/flags/hiargs.rs:149-159`), and the same doc's own third paragraph says "matched as literals". Basis: read.

2. **The docs promise certificates, but wrapped base64 is never matched.** `Base64::doc_long` lists "certificates … environment dumps" as use cases. PEM wraps at 64 columns and MIME at 76, and every generated literal is a single run without a newline (`base64.rs` `pattern_literals`). So a secret that straddles a line break is missed, even with `-U`. Either name this limit in the doc and the PR body, or drop "certificates". Basis: argued (the wrap widths come from the PEM/MIME specs, not the repo).

3. **The empty pattern behaves the opposite way from `-F`, which the flag says it implies.** `pattern_literals` returns `Vec::new()` for an empty query (`base64.rs`, the `query.is_empty()` early return). With the expansion empty, `matches_possible` at `crates/core/flags/hiargs.rs:539` returns false:
   - `rg --base64 ''` reports nothing, while `rg -F ''` matches every line.
   - `rg --base64 -v ''` prints every line.
   
   The encoding of the empty string is the empty string, so the `-F` behaviour is the consistent one. Basis: read.

4. **The "naturally free of duplicates" comment is wrong.** The doc comment on `pattern_literals` says each `(offset, lead, trail)` tuple gives a distinct pattern, so the result has no duplicates. Take the query `f` (0x66):
   - At offset 0 with trail = 0b0110, the two kept characters carry the bits `0110 0110 0110`.
   - At offset 2 with lead = 0b0110, they carry the same 12 bits.
   
   So the same literal is emitted twice. Any byte whose high and low nibbles match (`3`, `D`, `U`, `f`, `w`) does the same. Duplicates also appear across patterns: `-e a -e f` gives one shared literal (lead 6 + `a`, and `f` + trail 1). `literals_are_unique` misses all of this because it only tests `a`, `foo`, `hello` and one token. Meanwhile `Patterns::from_low_args` dedups on purpose (`hiargs.rs:1024-1033`: "it can actually lead to major slow downs"), and the expansion runs after that dedup. The cost is small: either fix the comment and test, or dedup the expanded vector. Basis: argued (bit arithmetic worked by hand, not run).

5. **Conflicting flags are silently accepted.** With `-i`, `-w` or `-x`, for example from a `RIPGREP_CONFIG_PATH` file, `--base64` still runs:
   - `-i` gives false positives.
   - `-w` and `-x` almost never match, because the literal sits inside a run of word characters.
   
   The doc only says "usually not meaningful". Either override these flags when `--base64` is set or document that they break it. Basis: read (`hiargs.rs:485-495` applies `case` and `boundary` to the expanded literals unchanged).

6. **No integration test.** Behaviour is only covered by unit tests in `base64.rs` and the flag-parsing tests. A test in `tests/feature.rs` running `rg --base64` over a fixture with an encoded needle would pin the end-to-end path through `HiArgs`. Basis: read.

## Lean

- **`Base64Mode` duplicates `base64::Alphabet`.** `lowargs.rs` adds a three-variant enum plus `alphabet()` only to map onto `Alphabet`. Storing `Option<crate::base64::Alphabet>` in `LowArgs` removes both, about 25 lines.
- **Unit tests overlap.** `matches_every_alignment` already covers `aligned_encoding_is_a_literal` (`foo` with empty prefix and suffix). `url_safe_literals_have_no_standard_only_chars` and `encode_url_safe_swaps_chars` test the same table swap. The default assertion at the top of `test_base64url` repeats `test_base64`. That's about 25 lines.
- **`encode` copies `base64_standard`.** It duplicates `crates/printer/src/jsont.rs:231-271` with the alphabet made a parameter. The body says why it wasn't reused (padding), which is fair across crates, so I'm not counting it.

Lean: -50 lines possible

I would not merge this as it stands. The first step is an issue where the maintainer agrees to the feature; the nits are small next to that.
