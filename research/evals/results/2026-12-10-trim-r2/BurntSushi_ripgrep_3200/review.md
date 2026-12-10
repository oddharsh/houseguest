I'd close this PR. The man page sentence it edits was already correct, and the replacement is both wrong syntax and broken roff.

Important: 1, Nit: 0, Pre-existing: 0

### Important

**The PR's premise is wrong and the new text is incorrect: it turns a correct doc line into an invalid regex and broken roff**

`crates/core/flags/defs.rs:7539` changes `\fB\\b{start-half}\fP and \fB\\b{end-half}\fP` to `\fB\{end-half}\b\fP`. The body says `\b{end-half}` "should be `{end-half}\b`", calling it a typo. It isn't one.

- **What the code does:** `-w` routes through `crates/core/flags/hiargs.rs:424` and `:476` (`BoundaryMode::Word => builder.word(true)`). That calls `crates/regex/src/config.rs:316-330` (`into_word`), which wraps the pattern in `Hir::look(WordStartHalf*)`, then the HIR, then `Hir::look(WordEndHalf*)`.
- **What the original line meant:** in regex syntax, `\b{end-half}` is one assertion, the half word boundary at the end of a match. It is the same kind of token as `\b{start-half}`. So the original sentence matches the code exactly.
- **Why `{end-half}\b` is wrong:** it isn't a valid regex token. Appended to a pattern, the regex crate would parse `{end-half}` as a bad repetition or as literal text, followed by a full `\b`. Neither is what `-w` does.
- **The roff breaks too:** this is a raw string `r"..."` rendered as roff. The old `\\b` printed a literal `\b`. The new text has `\{`, which is groff's begin-conditional-block escape, and `\b\fP`, which groff reads as the bracket-building escape `\b'…'`. `man rg` would render this passage garbled or drop part of it, instead of showing `\b{end-half}`. The PR also drops the `\\` the line had, so it is no longer parallel with the `\fB\\b{start-half}\fP` on line 7538 just above it.

Concrete case: `rg -w foo` compiles to `\b{start-half}(?:foo)\b{end-half}`, per `config.rs:316-330`. That is exactly what the current man page says. After this PR, `man rg` would show either broken output or a pattern (`{end-half}\b`) that doesn't describe ripgrep's behavior.

This is a one-line, docs-only change, so there's nothing to trim and no peer checks to compare.

Would not merge.
