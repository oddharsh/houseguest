I'd request changes on this PR, not merge it.

Important: 2, Nit: 4, Pre-existing: 0

## Important

**1. Scope: two new flags arrive with no issue behind them, and they only generate patterns, which users can already do outside ripgrep**
- `crates/core/flags/defs.rs:47-48` registers `&Base64` and `&Base64Url`. `crates/core/flags/hiargs.rs:145-160` rewrites the patterns.
- The repo has no CONTRIBUTING file. The only route it offers for new behaviour is `.github/ISSUE_TEMPLATE/feature_request.md` ("Suggest a new feature for ripgrep… imagine what the ideal documentation… would look like"). The body links no issue.
- The whole feature runs before the matcher. It turns each pattern into ≤264 literals and sets `fixed_strings = true`. Nothing in searching, printing or the matcher changes. So `rg --base64 admin` gives the same result as `rg -F -f <(gen-b64-literals admin)`, where that is a small script wrapping `pattern_literals`.
- BurntSushi is very careful about adding flags. Two permanent flags, plus their negations, plus a zsh completion block, for something a script can do is the likeliest reason he closes this. At minimum he'd ask for an issue first.
- The body should explain why it can't live outside ripgrep, or link the issue where that was agreed.

**2. The flag docs describe the mechanism wrongly and promise matches that can't happen**
- `crates/core/flags/defs.rs` (`Base64::doc_long`, around diff lines 361-382) says each pattern "is transformed into a regex that matches any base64 encoding". It also says "The generated regex enumerates every such alignment, so a match will be found regardless of where the literal sits".
- No regex is built. `hiargs.rs:151-158` passes literal strings with `fixed_strings = true`. `crates/core/base64.rs` says so itself ("skip regex parsing entirely").
- "Regardless of where the literal sits" is false for wrapped base64. PEM wraps at 64 columns and MIME at 76, and the body's own example is a wrapped certificate. If the encoded secret crosses a line break, ripgrep searches line by line without `-U`, so it finds nothing and the user isn't told.
- The short-query false positives the body admits never reach the man page. A query like `a` expands to 48 two-character literals that match a large share of base64 lines.
- The man page is the only place users learn this flag's limits, so these need fixing:
  - Say "literals", not "regex".
  - State the line-wrapping limit.
  - Note that patterns of 1–2 bytes match a lot of unrelated data.

## Nits

- **Empty pattern:** `rg --base64 ''` silently matches nothing.
  - `crates/core/base64.rs:71-73` returns no literals for an empty query. `hiargs.rs:539` then sees an empty pattern list, and `matches_possible()` returns false.
  - Without `--base64`, `rg ''` matches every line, and `rg --base64 -v ''` prints every line.
  - It also quietly drops an empty `-e ''` when other patterns are given. Either map the empty query to `""` or document the behaviour.
- **AI disclosure misattributes the encoder:** the body says Claude "wrote the base64-encoder".
  - `encode` in `crates/core/base64.rs:138-175` is a near-verbatim copy of `base64_standard` in `crates/printer/src/jsont.rs:231-274`. Only the alphabet parameter changed and the `=` padding was dropped.
  - Copying is reasonable here, since that function is private to `grep-printer`. But the body should say it's adapted from that function and that a matching comment belongs in the code, so the two copies are known to be linked.
- **Long doc line:** `defs.rs` doc_long line "using the standard alphabet defined in RFC 4648 (with \fB+\fP and \fB/\fP). This is useful for searching for" is much longer than the ~79 columns the other `doc_long` strings wrap at. rustfmt doesn't wrap string contents, so it won't be caught automatically.
- **No end-to-end test:** there are only unit tests and flag-parsing tests.
  - New flags in this repo usually get a test in `tests/feature.rs` that runs `rg` from start to finish.
  - Such a test would cover the hiargs wiring: `fixed_strings` being forced on, and how it combines with `-e`/`-f` and `--smart-case`.

## Pre-existing

None.

## Lean

- **`Alphabet` repeats `Base64Mode`.**
  - Three things say the same thing: `crates/core/base64.rs:21-45` (the `Alphabet` enum and `table()`), `crates/core/flags/lowargs.rs:555-565` (`Base64Mode::alphabet()`), and the `match` in `hiargs.rs:149`.
  - `expand_patterns` could take `&'static [u8; 64]` (or `Base64Mode` itself), with `STANDARD`/`URL_SAFE` made `pub(crate)`. That removes the second enum and both mapping functions, about 25 lines.
- **Rung 1:** if the maintainer accepts only one alphabet, or a single `--base64` flag that takes a value, about 60 of the flag and completion lines go too.

Lean: -25 lines possible
