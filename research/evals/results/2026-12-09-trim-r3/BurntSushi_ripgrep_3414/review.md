Important: 1, Nit: 5, Pre-existing: 0

### Important

**1. Two new CLI flags, with no issue discussed first, for something `-F -f` already does** (`crates/core/flags/defs.rs:340-474`, `crates/core/flags/hiargs.rs:145-160`, `crates/core/base64.rs`)

- **The flags add nothing new to what ripgrep can search.** `HiArgs::from_low_args` (`hiargs.rs:149-160`) only replaces each pattern with a list of fixed strings and turns on `fixed_strings`. A 20-line script can print the same list today, and `rg -F -f <(b64pats admin)` searches for it. The PR still adds `--base64`, `--base64url` and their two `--no-` forms, plus a 284-line module ripgrep would then maintain.
- **The route for features is an issue, not a PR.** `.github/ISSUE_TEMPLATE/feature_request.md` sends feature requests to an issue. It names only one kind of change to open as a PR directly: "the addition or change of default file types". The body links no issue, so this flag was never discussed.
- **The use is narrow and the body admits its limits.** It's secret-scanning in base64 blobs. The body says queries of two bytes or fewer produce "many false positives". By my count, `rg --base64 a` expands to 48 two-character literals, so about 1.2% of positions in random base64 match.

Without agreement in an issue that ripgrep should own this rather than a wrapper script, I'd close it. If the maintainer does agree, the remaining points below still apply.

### Nits

- **The docs say "regex", but it builds fixed strings.** `defs.rs:363` says each pattern "is transformed into a regex", and `defs.rs:442` says "how the rewritten regex is built". The code produces fixed strings. `defs.rs:364` is also much longer than the ~79 columns the surrounding doc text keeps to.
- **"Literal byte string" overclaims.** The doc says each pattern is read as a literal byte string, but patterns must be valid UTF-8: `hiargs.rs:1019-1021` bails with "pattern given is not valid UTF-8". So `--base64` can't find a binary key prefix like `\xde\xad`, which is a natural use for this feature. The doc should say UTF-8 text.
- **Certificates are a named use case, but wrapped lines are missed.** `defs.rs:366` lists "certificates". PEM wraps at 64 columns and MIME at 76, and any encoding that crosses a line break won't match in the default line-oriented mode. The doc should say so.
- **No end-to-end test.** All tests are unit tests in `base64.rs` or flag-parsing tests in `defs.rs`. Nothing in `tests/` runs `rg --base64` on a file or checks how it combines with `-i`/`-w`/`-x`, which the doc warns about but doesn't stop.
- **Copied encoder.** `base64.rs:138-175` copies `crates/printer/src/jsont.rs:231-274` (`base64_standard`) almost line for line. The body admits this, but two copies will drift. See Lean for a way to shrink the copy.

### Lean

- **Encoder remainder arms (`base64.rs:154-173`, ~20 lines).** Pad `padded` with zero bytes to a multiple of 3 and slice the encoded output to the number of characters you need. Then the remainder `match` goes away and `encode` is just the `chunks_exact` loop.
- **Overlapping tests (`base64.rs:208-247`, ~25 lines).** `aligned_encoding_is_a_literal` and `url_safe_literals_have_no_standard_only_chars` add little beyond `matches_every_alignment` and `encode_url_safe_swaps_chars`, which already cover alignment and the alphabet.

Lean: -45 lines possible

I wouldn't merge this in its current form.
