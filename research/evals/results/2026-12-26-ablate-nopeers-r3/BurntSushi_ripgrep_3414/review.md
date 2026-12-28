Important: 1, Nit: 5, Pre-existing: 0

I wouldn't merge this as it stands. My main concern is scope: it isn't clear the feature belongs in ripgrep at all. The base64 code looks correct to me. I read the bit-offset logic and found no wrong output. I couldn't run the tests here because shell access was denied.

## Important

### Scope: a new user-facing feature with no prior discussion

**1. `--base64` / `--base64url` add two flags, a new `crates/core/base64.rs` module (284 lines) and a new `LowArgs` field, for something users can already do with `-F -f`.**
- **What the PR adds:** `crates/core/flags/defs.rs:341-475` and `crates/core/flags/hiargs.rs:145-160`.
- **Why `-F -f` already covers it:** All the feature does is expand each pattern into up to 264 fixed strings (`base64.rs:69-72`) before matching. The hiargs hook then just swaps in those literals and turns on `fixed_strings`. So `rg -F -f <(gen-b64-literals admin)` gives exactly the same results today, with no new flags in ripgrep.
- **No prior discussion:** The body links no issue. The repo has a feature-request template (`.github/ISSUE_TEMPLATE/feature_request.md`) that asks for motivation and example usage. The README (`README.md:163`) says the project started out "not wanting to add every feature under the sun".
- **Known false positives:** The body itself says queries of 2 bytes or fewer give "many false positives". That is a ranking limit the maintainer would own forever.
- **What I'd expect:** The maintainer would ask for an issue first, and would likely point at doing the expansion outside ripgrep.
- Holds if: BurntSushi wants a pattern-expansion flag for this use case in core ripgrep.
- Basis: argued. The maintainer's scope preference is inferred. No written CONTRIBUTING rule requires an issue first.

## Nits

- **Docs describe the mechanism wrongly.**
  - `crates/core/flags/defs.rs:364` and `:372` say the pattern "is transformed into a regex" and talk about "the generated regex". `:443` says "rewritten regex". In fact the code builds a set of fixed literals (`hiargs.rs:149-159`, with `fixed_strings` forced to `true`).
  - The module doc at `crates/core/base64.rs:7-8` says it will "trim the chars that cover those unknown bits". The code doesn't do that. It keeps the boundary chars and enumerates every lead/trail value for them (`base64.rs:100-123`, `encoded[offset..encoded.len() - 1]`).
  - Line 365 of the doc string is also longer than the roughly 79 columns the rest of `doc_long` uses.
  - Basis: read.
- **An empty pattern now matches nothing.** `rg --base64 ''` matches nothing, but `rg ''` matches every line. `pattern_literals` returns an empty `Vec` for an empty query (`base64.rs:64-66`). That leaves `patterns.patterns` empty, so `matches_possible` returns false (`hiargs.rs:539`). The empty string's encoding is empty, which every line contains. `rg -v --base64 ''` flips to printing everything. Basis: read.
- **`-i` and `-x` silently give wrong results.**
  - `-i` (also from a config file) gives false positives against case-sensitive base64. The case mode is still passed through at `hiargs.rs:485-489`.
  - `-x` will almost never match. The doc warns about `-i` and `-w` but not `-x`.
  - Forcing case-sensitive matching under `--base64` would be safer than "usually not meaningful".
  - Basis: read.
- **No end-to-end test.**
  - The hiargs wiring has no test: forcing `fixed_strings`, combining with `-e`/`-f`, and real output.
  - The repo puts flag behavior tests in `tests/feature.rs` via `rgtest!`. This PR's tests are all unit tests in `base64.rs` and `defs.rs`.
  - Basis: read.
- **`encode` is copied from the printer crate.** `crates/core/base64.rs:131-171` is a line-for-line copy of `crates/printer/src/jsont.rs:231-271`, minus the `=` padding. The body admits this. Sharing one encoder across crates would mean public API, so a maintainer may accept the copy. I'm noting it only because they may ask. Basis: read.

## Lean
- **`Base64Mode` duplicates `Alphabet`.** `Base64Mode` plus its `alphabet()` mapping (`crates/core/flags/lowargs.rs:232-258`) is a second enum that exists only to convert into `base64::Alphabet`. `LowArgs::base64: Option<base64::Alphabet>` does the same job in about 27 fewer lines. The flag `update` fns would set `Some(..)` or `None`, and `hiargs.rs` would match on it directly.
- **Two tests guard nothing that matters.**
  - `literals_are_unique` (`base64.rs:203-223`) checks an invariant whose violation would be harmless, since the matcher tolerates duplicate literals.
  - `url_safe_literals_have_no_standard_only_chars` (`:225-234`) is already covered by `encode_url_safe_swaps_chars` plus `matches_every_alignment`.
  - Dropping both saves about 30 lines.

Lean: -57 lines possible
