I've finished reading the diff and the code behind `-w`. Here is the review.

Important: 1, Nit: 0, Pre-existing: 0

**Important**

*Correctness: the PR turns accurate docs into wrong ones.*

- **`crates/core/flags/defs.rs:7539`** changes `\fB\\b{end-half}\fP` to `\fB\{end-half}\b\fP`. Two separate things are wrong with the new text.

  1. **The original text was right.** The body says `\b{end-half}` "seems incorrect" and should be `{end-half}\b`. But `\b{end-half}` is real syntax in the `regex` crate: it is the "half" word-boundary assertion, the counterpart to `\b{start-half}`. It's also exactly what `-w` does. At `crates/regex/src/config.rs:316-329`, `into_word()` wraps the pattern as `concat[Look::WordStartHalf{Unicode,Ascii}, hir, Look::WordEndHalf{Unicode,Ascii}]`, and those `Look` values are what `\b{start-half}` and `\b{end-half}` compile to. So "surrounding every pattern with `\b{start-half}` and `\b{end-half}`" was literally true.
     - In regex syntax, `{end-half}\b` doesn't mean "end of match at a word boundary". It would parse as the literal text `{end-half}` followed by `\b` (or fail to parse as a repetition).
     - The body itself says "The feature itself works as intended", which confirms nothing was broken.
     - A user who copies the new form would get a pattern that does something else entirely, e.g. `rg 'foo{end-half}\b'`.

  2. **It breaks the roff markup.** This text is a raw string fed to the man-page generator. The old line wrote `\\b` so it would render as a literal `\b`, the same convention used for `\fB\\b{start-half}\fP` on line 7538 and at line 4927. The new line has bare `\{` and `\b`, and both are roff escapes: `\{` opens a conditional block and `\b'…'` is bracket-building. `man rg` would print garbled or dropped text right where the PR means to fix it.

  **Fix:** drop the change. The existing line is correct. If anything, a sentence pointing readers to the `regex` crate's docs on `\b{start-half}`/`\b{end-half}` would clear up the confusion that led to this PR.

I would not merge this; I'd close it with a note explaining that `\b{end-half}` is valid regex syntax.
