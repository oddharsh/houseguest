Important: 2, Nit: 4, Pre-existing: 0

## Important

**1. Nothing tests the `hiargs.rs` wiring, which is the part that makes the flag work.** Bug class: the end-to-end behaviour has no test.
- `crates/core/flags/hiargs.rs:149-160` replaces the patterns and forces `fixed_strings = true`. No test calls this code.
  - `test_base64` and `test_base64url` in `defs.rs` only check that `LowArgs.base64` gets set.
  - Every test in `crates/core/base64.rs` calls `pattern_literals` directly and builds its own `RegexMatcherBuilder::new().fixed_strings(true)`. So they never use the `fixed_strings` value that ripgrep itself computes.
- **How it breaks:** suppose a later refactor changes line 150/160 back to plain `low.fixed_strings`. The expanded literals contain `+` and `/`, so they would be parsed as regexes. A literal that starts with `+` fails to parse ("repetition operator missing expression"), and others silently match the wrong text. Every current test still passes.
- **House convention:** a new search flag gets an `rgtest!` in `tests/feature.rs`, which already has 67 of them. This PR adds nothing under `tests/`.
- **Fix:** add one `rgtest!` that writes a file containing `YWRtaW4` plus an encoding of `admin` at a non-zero offset (e.g. `1hZG1pbj`, from the body's example), then asserts that `rg --base64 admin` matches both lines and `rg --base64url` behaves the same way.

**2. The docs describe a regex the code never builds.** Bug class: the user docs and comments describe a design that was replaced.
- `defs.rs` (doc_long of `Base64`):
  - "is transformed into a regex that matches any base64 encoding"
  - "The generated regex enumerates every such alignment"
- `defs.rs` (doc_long of `Base64Url`): "how the rewritten regex is built"
- `base64.rs:29`: "Which base64 alphabet to use when generating a search regex."
- **What the code actually does:** `expand_patterns` returns a list of fixed strings, which goes through the normal `-F` path. This matters for users, not just wording. A user who reads "regex" will expect `-w`/`-x` and the regex-size flags to behave as they do for a regex. For example, `rg --base64 -x admin` can never match, because every literal is cut off at both ends.
- **Fix:** say "a set of literal strings" everywhere. Then state plainly that `-x`/`-w` will not match, rather than calling them "usually not meaningful".
- **Same doc_long:** the line `using the standard alphabet defined in RFC 4648 (with \fB+\fP and \fB/\fP). This is useful for searching for` is about 110 columns. Every other doc_long in `defs.rs` is wrapped at 79.

## Nit

- **Empty pattern:** `base64.rs:70-72` returns `vec![]` for an empty query, and `empty_query_returns_no_literals` locks that in.
  - `rg --base64 ''` exits 1 with no output, but `rg ''` and `rg -F ''` match every line.
  - A blank line in a `-f` file is silently dropped instead of matching everything.
  - The empty string is a substring of any base64 text, so `vec![String::new()]` would be the faithful expansion. If dropping it is deliberate, say so in the doc.
- **Misleading comments at `base64.rs:116-119` and `125-126`:** "Skip the leading chars covered by `lead`" is wrong. `encoded[offset..]` skips the characters covered by the zero padding and *keeps* the character that mixes `lead` bits with query bits. That character is exactly what `lead` is enumerating. Someone who "fixes" the slice to match the comment would lose every match at a non-zero offset.
- **Em dashes:** `base64.rs:32` and `base64.rs:34` use them ("RFC 4648 Section 4 — uses `+/`"). No other Rust file under `crates/` does. Use plain ASCII like the files around it.
- **Duplicate enum (lean):** `Base64Mode` (`lowargs.rs:232-258`) is `Option<base64::Alphabet>` under another name, plus an `alphabet()` that converts one to the other.
  - The repo already handles this shape in `lowargs.rs:42`: `boundary: Option<BoundaryMode>`, where the enum has only the real variants.
  - Use `base64: Option<Base64Mode>` with `{ Standard, UrlSafe }`, give that enum the `table()` method, and delete `base64::Alphabet` and `Base64Mode::alphabet()`. That removes about 20 lines and one conversion.
  - Also at `base64.rs:79`: `Vec::with_capacity(264)` on a vector that is returned right away and flattened into another one has no measured reason. Use `Vec::new()`.

## Notes that are not findings

- **AI disclosure:** the body says Claude Code wrote the encoder. There's no written AI policy (`policy.md` found none), so this isn't a violation.
- **Copied encoder:** `encode` is a near-verbatim copy of `base64_standard` in `crates/printer/src/jsont.rs:231`, parameterised by alphabet and without the padding. The body explains this, and the original is private to another crate, so reusing it would mean adding to the public API. That's reasonable.
- **Scope risk:** no issue is linked for a new pair of public flags. Nothing written says one is required, but this is the most likely reason the maintainer would decline the PR regardless of the code.

Would not merge until #1 and #2 are fixed.

Lean: -22 lines possible
