Important: 3, Nit: 4, Pre-existing: 0

I'd request changes. The core algorithm looks correct: `matches_every_alignment` checks it against real encodings. The problems are scope, comments that describe a different algorithm, and the untested wiring.

## Important

**1. Two new public flags arrived with no linked issue, and the feature already works without them.**
- **What the repo asks:** `.github/ISSUE_TEMPLATE/feature_request.md` routes feature requests to an issue ("Please describe the behavior you want and the motivation…"). The one stated exception is "If you're requesting the addition or change of default file types, please open a PR. We can discuss it there if necessary."
- **What the PR does:** `--base64`, `--no-base64`, `--base64url` and `--no-base64url` are four new switches, plus a 284-line module (`crates/core/base64.rs`). The body links no issue.
- **Why it needn't live in rg:** the whole feature is "turn each query into ≤264 literals, then search with `-F`." `pattern_literals` touches nothing inside ripgrep. It only needs `grep::regex` in a test. A 30-line script that writes the literals to a file gives the same result today: `rg -F -f literals.txt`.
- **Fix:** without a maintainer agreeing to the feature first, this is the most likely reason the PR gets closed.

**2. The comments and docs describe an algorithm the code doesn't run.**
- **What the code actually does:** it keeps the partial characters that mix query bits with lead/trail bits, and enumerates every value they can take. What it trims are characters built only from the zero padding.
- **Worked example,** `q = "a"`, offset 0: `padded = [0x61, trail<<4]` encodes to 3 characters.
  - Character 1 is `(0x61&3)<<4 | trail`, which depends on `trail`. It is kept.
  - Character 2 is `(tb & 0xF)<<2 == 0`, always `A`. That is the one dropped.
  - Offset 2 works the same way: characters 0–1 are built only from `[0, lead&0xF]` with zero high bits, and character 2 holds `lead`.
- **Where the text is wrong:**
  - `crates/core/base64.rs:5-6`: "trim the chars that cover those unknown bits".
  - `crates/core/base64.rs:110-113`: "Skip the leading chars covered by `lead` and drop the trailing char covered by `trail`".
  - `crates/core/base64.rs:119-120`: same claim in the `else` branch.
  - `crates/core/flags/defs.rs:364`: "transformed into a regex". The output is fixed strings, not a regex.
  - `crates/core/flags/defs.rs:443`: "how the rewritten regex is built".
- **The body has the same problem:** "the final (fixed-string) patterns do not require any prefix" contradicts the code, which does constrain the lead bits.
- **Why it matters:** the next person to touch this module will "fix" the code to match the comment and break it.

**3. No test catches a regression in the wiring that forces `-F`.**
- **The gap:** `crates/core/flags/hiargs.rs:149-160` forces `fixed_strings = true`. The unit tests build their own `RegexMatcherBuilder::new().fixed_strings(true)` (`base64.rs` `matches_every_alignment`), so they never run through `HiArgs`.
- **The failure:** change the `Some` arm's `true` to `low.fixed_strings` and every test still passes. Meanwhile any literal containing `+` is read as a regex repetition. `+` is alphabet index 62, which comes from bytes like `0xfb`, so this happens.
- **How the repo does it:** user-facing flags get an end-to-end `rgtest!` in `tests/feature.rs` (67 of them exist).
- **Fix:** add one `rgtest!` that runs `rg --base64 <q>` on a fixture holding an encoded literal with `+` or `/` in it.

## Nit

- **`-x`/`--line-regexp` and `-w`/`--word-regexp` silently return nothing** (`defs.rs:376-379`). The docs only say combining with `-i`/`-w` is "usually not meaningful."
  - With `-w`, base64 neighbours are word characters, so `rg --base64 -w admin` never matches inside a blob.
  - With `-x`, a line would have to equal one fragment exactly.
  - Either reject these combinations or say they miss matches, and name `-x` too.
- **`rg --base64 ''` matches nothing,** while `rg ''` matches every line. `pattern_literals` (`base64.rs:71-73`) returns an empty `Vec`, so the pattern disappears. Since the empty string sits inside every encoding, matching everything is the consistent result.
- **Wrapped base64 isn't covered, but the docs promise it is.** `defs.rs:366-373` advertises certificates and says a match "will be found regardless of where the literal sits." PEM/MIME wraps at 64 or 76 characters, so a secret that straddles a line break is never found. The body's own example comes from a PEM block. Add one sentence about this limit.
- **`doc_long` reads like marketing** (`defs.rs:367-368`, `438-440`): "JWTs, OIDC ID tokens, signed URLs, S3 pre-signed requests…". Other flag docs in `defs.rs` describe behaviour, not use cases.

## Lean (contributor lines only)

- **`Base64Mode` duplicates `base64::Alphabet`** (`lowargs.rs:232-258`): an `Off` variant plus an `alphabet()` conversion. `LowArgs` already models an optional mode as `Option<…>`, e.g. `boundary: Option<BoundaryMode>` at `lowargs.rs:42`. Storing `base64: Option<base64::Alphabet>` deletes the enum and the conversion, and the `match` at `hiargs.rs:149` becomes an `if let`.
- **Capacity pre-sizing with no measurement** (`base64.rs:76-82`): `Vec::with_capacity(264)` plus its 3-line justification, and `with_capacity(query.len() + 3)` plus 2 lines. This runs once per pattern at startup. Plain `Vec::new()` is enough.
- **`aligned_encoding_is_a_literal`** (`base64.rs:208-214`) is covered by `matches_every_alignment`: `"foo"` with an empty prefix and suffix encodes to `Zm9v`, which must match.

(The `encode` near-copy of `crates/printer/src/jsont.rs:231` is fine. Sharing it would mean adding to the public API of the separate `grep-printer` crate, and the body explains why it didn't reuse it.)

Lean: -35 lines possible
