Important: 2, Nit: 0, Pre-existing: 0

**Important: the documented equivalence is now wrong**

1. **`crates/core/flags/defs.rs:7539`: the old text was right, and the new text describes a regex that doesn't exist.** `\b{end-half}` is a real assertion in Rust's regex syntax: the "end half" word boundary. It is exactly what `-w` builds. `crates/regex/src/config.rs:316-331` (`into_word`) wraps the pattern in `Look::WordStartHalf{Unicode,Ascii}` before it and `Look::WordEndHalf{Unicode,Ascii}` after it. So "surrounding every pattern with `\b{start-half}` and `\b{end-half}`" matches the code. The PR body reads `\b{end-half}` as "a `\b` boundary followed by `{end-half}`". That reading is the factual error the change rests on. The replacement, `{end-half}\b`, isn't valid regex syntax. Neither is the `\{end-half}\b` that actually lands in the source. A user who copies it to reproduce `-w` would either get a parse error or match the literal text `{end-half}` followed by `\b`. The body itself says "The feature itself works as intended", so only the doc changed, and it changed from right to wrong. A maintainer would close this.

**Important: the edit breaks the roff/help escaping**

2. **`crates/core/flags/defs.rs:7539`: the new string drops the doubled backslash the line above uses.** The line above writes `\fB\\b{start-half}\fP`, where roff turns `\\` into a literal backslash. The new line writes `\fB\{end-half}\b\fP`.
   - **Man page:** `\{` is roff's conditional-block-begin escape and `\b'…'` is its bracket-building escape. `rg --generate man` would therefore render garbage or drop text instead of showing the PR's claimed `{end-half}\b`.
   - **`rg --help`:** `crates/core/flags/doc/help.rs:254-258` strips `\fB`/`\fP` and turns `\\` into `\`. It leaves `\{` alone, so `--help` would show `\{end-half}\b`. That differs from both the PR's stated intent and the man page.

   Even if the semantic change in finding 1 were right, the line is malformed for both renderers.

Not would merge. The right outcome is to leave the line as it was. At most, a sentence could explain that `\b{start-half}` and `\b{end-half}` are regex half-boundary assertions; the regex crate documents them that way.
