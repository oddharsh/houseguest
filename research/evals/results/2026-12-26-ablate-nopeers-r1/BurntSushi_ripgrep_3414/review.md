Important: 1, Nit: 4, Pre-existing: 0

**Important**

**1. A new pair of top-level flags for a niche use, with no issue or prior discussion, when users can already get the same result from existing flags** (`crates/core/flags/defs.rs:341-475`, `crates/core/base64.rs`, `crates/core/flags/hiargs.rs:145-160`)

- **What the PR adds:** two documented switches (`--base64`, `--base64url`), their negations, zsh completions, a new `LowArgs` field and enum, and a 284-line module. It links no issue. The repo's route for new features is `.github/ISSUE_TEMPLATE/feature_request.md` ("Please describe the behavior you want and the motivation…").
- **Users can already do this:** the flags only rewrite the pattern list into fixed strings (`hiargs.rs:149-159` swaps `patterns.patterns` for `expand_patterns(...)` and forces `fixed_strings = true`). Nothing in the matcher or searcher changes. A short script that writes those literals to a file, followed by `rg -F -f literals.txt`, gives the same results.
- **README sets the bar:** `README.md:163` says "Despite initially not wanting to add every feature under the sun to ripgrep…". The flags would add permanent CLI surface and man-page text for a credential-scanning use that sits outside ripgrep's core job. Every other search flag would then need defining behaviour alongside them; the flag doc already says `-i`/`-w` are "usually not meaningful".
- **The body's own limit adds weight:** it admits that queries of length ≤ 2 produce "many false positives". For `rg --base64 a`, the offset-0 and offset-2 literals are 2 characters long, so the flag matches almost any base64 text.
- **What to ask for:** open a feature request first, and point to the `rg -F -f` workaround in it.

Basis: argued. The inferred step is that this maintainer would decline or want an issue first. The README line and issue template are quoted, but his position on this particular feature can't be read from the repo.

**Nits**

1. **The docs say "regex" but the code builds literals.** `defs.rs` `Base64::doc_long` says each pattern "is transformed into a regex that matches any base64 encoding". `Base64Url::doc_long` says "See \flag{base64} for the full description of how the rewritten regex is built". The code produces fixed-string literals (`base64.rs:41-55`). Separately, the line "using the standard alphabet defined in RFC 4648 (with \fB+\fP and \fB/\fP). This is useful for searching for" is far over the ~79-column wrap the rest of the doc strings in `defs.rs` keep. Basis: read

2. **`rg --base64 ''` matches nothing, but `rg -F ''` matches every line.**
   - `pattern_literals` returns `Vec::new()` for an empty query (`base64.rs:65-67`), so the pattern list ends up empty.
   - `hiargs.rs:539-540` then turns the search off: `if self.patterns.patterns.is_empty() && !self.invert_match { return false; }`.
   - The base64 encoding of the empty string is the empty string, so `--base64` should behave like `-F` here.

   Basis: read. I could not build or run it here; cargo was denied.

3. **The docs don't say that line-wrapped base64 is missed.** The flag doc names "certificates" as a target. PEM and MIME base64 wrap at 64 or 76 columns, and ripgrep searches line by line, so an encoded secret that crosses a wrap is never matched. One sentence in the doc or the PR body would cover it. Basis: argued (whether real inputs wrap at the query's position is inferred).

4. **Lean: `Base64Mode` repeats `base64::Alphabet`.**
   - `Base64Mode` has three variants (`lowargs.rs:232-258`), and `alphabet()` exists only to map them onto `Option<base64::Alphabet>`.
   - `LowArgs.base64: Option<crate::base64::Alphabet>` would remove the enum and the mapping.
   - The match in `hiargs.rs` would read the field directly.

   The counter-argument is that the house keeps `LowArgs` value types in `lowargs.rs` (`EngineChoice`, `BinaryMode`), so this is optional. Basis: read

Not findings:
- **Negation resets the other flag:** `--base64 --no-base64url` turning base64 off copies the existing `--pcre2` / `--no-auto-hybrid-regex` pattern (`defs.rs:296`, `defs.rs:5516-5520`).
- **`encode` duplicates `base64_standard`:** `crates/printer/src/jsont.rs:231` is private to a different crate and pads its output, as the body explains.

Lean: -25 lines possible

I would not merge this as it stands without a feature request that the maintainer has agreed to.
