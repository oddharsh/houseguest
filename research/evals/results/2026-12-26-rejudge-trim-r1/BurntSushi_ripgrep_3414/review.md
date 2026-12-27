Important: 2, Nit: 4, Pre-existing: 0

### Important

**Scope: a new flag pair for something users can already do outside ripgrep**

1. `crates/core/flags/defs.rs:340-474`, `crates/core/flags/hiargs.rs:145-160`, `crates/core/base64.rs` (new, 284 lines). The PR adds two new flags, `--base64` and `--base64url`, plus a new module, and no issue shows the maintainer agreed to them. The body links no issue or prior discussion. The repo's `.github/ISSUE_TEMPLATE/feature_request.md` sends feature proposals to an issue first. Only default file-type changes are invited straight to a PR.

   The bigger problem is that the whole feature rewrites patterns before ripgrep sees them. All `base64::expand_patterns` does is turn each query into up to 264 fixed strings, and the code then sets `fixed_strings = true`. Users can already get exactly the same behaviour today with `rg -F -f <(some-b64-variants admin)`. The generator is a ~30-line script, which matches the Go prototype the body says the author started from.

   So this adds a permanent pair of switches (also new zsh completion lines and man-page text) for a niche, security-scanning use case that needs no ripgrep internals. This maintainer has kept the flag surface conservative. I'd expect "please open a feature request first" or "do this with `-F -f`" before any line-level review.

   Holds if: the maintainer hasn't already approved this feature somewhere this offline clone can't show (an issue or chat).

**Correctness: `--base64` silently gives wrong results when combined with match-mode flags**

2. `crates/core/flags/hiargs.rs:149-160`. The expansion forces `fixed_strings` but leaves `low.case` and `low.boundary` unchanged. Those values still reach `matcher_rust` (`hiargs.rs:485-495`) and `matcher_pcre2` (`hiargs.rs:433-443`).

   - **`-i`:** a user with `--ignore-case` in `RIPGREP_CONFIG_PATH`, or who types `rg -i --base64 admin`, gets case-insensitive matching of the encoded literals. Base64 is case-sensitive, so `YWRtaW4` also matches `ywrtaw4`, `YwRtAw4` and similar strings that don't decode to "admin". Every such hit is a false positive, with no warning.
   - **`-w` and `-x`:** the expanded literals sit inside longer base64 runs, which are all word characters. So `rg -w --base64 admin` finds almost nothing, again with no warning.

   The doc text (`defs.rs:376-379`) admits these combinations are "usually not meaningful" but leaves them in place. Ripgrep's usual practice when flags conflict is to define what wins or to raise an error. The fix is small: under `--base64`, force `CaseMode::Sensitive` and either error on `low.boundary` or clear it. A test with `-i` should come with it.

### Nits

- **Doc text describes the wrong mechanism** (`crates/core/flags/defs.rs:363`, `:371-372`, `:442`). The man page says the pattern "is transformed into a regex" and talks about "the generated regex" and "the rewritten regex". The code builds fixed-string literals, not a regex, so the text contradicts its own "implies `--fixed-strings`" paragraph.
- **Over-long doc line** (`crates/core/flags/defs.rs:364`). This line runs past 79 columns, while the neighbouring `doc_long` strings are hand-wrapped at that width.
- **No end-to-end test.** Nothing under `tests/` exercises `--base64` through the CLI. The unit tests cover `pattern_literals` and flag parsing, but not the `hiargs.rs` wiring that forces `fixed_strings`, which is where finding 2 lives.
- **Encoder provenance in the body is inaccurate** (`crates/core/base64.rs:138-175`). It is a line-for-line copy of `crates/printer/src/jsont.rs:231-274` (`base64_standard`) with the alphabet passed in as a parameter and the `=` padding removed. The body credits Claude Code with writing it, rather than saying it was copied. Copying is defensible, since the original is private to `grep-printer` and exposing it would be a public-API change. But the body should say it's a copy so the maintainer knows there are now two copies to keep in sync.

### Lean
- **Extra mode type** (`crates/core/flags/lowargs.rs:232-258`). `Base64Mode` and its `alphabet()` conversion just restate `base64::Alphabet` plus "off". `LowArgs::base64: Option<base64::Alphabet>` does the same job, and the `match` in `hiargs.rs` reads it directly (~-25 lines).
- **Overlapping tests** (`crates/core/base64.rs:208-247`). `aligned_encoding_is_a_literal` and `url_safe_literals_have_no_standard_only_chars` are already covered by `matches_every_alignment` together with `encode_url_safe_swaps_chars` (~-20 lines).
- **Long comments** (`crates/core/base64.rs:1-19`, `:47-69`). The module doc and the function docs repeat each other and the flag docs (~-10 lines).

Lean: -55 lines possible

I would not merge this as it stands. Finding 1 needs the maintainer to agree to the feature first, and finding 2 needs fixing even if they do.
