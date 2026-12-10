Important: 2, Nit: 0, Pre-existing: 0

## Important

### The PR's premise is wrong: `\b{end-half}` is correct as written

**crates/core/flags/defs.rs:7539**: the PR changes `\b{end-half}` to `{end-half}\b` because, in the body's words, "`\b{end-half}` should be `{end-half}\b` meaning the END of the pattern match aligns with a word boundary."

That misreads the regex syntax. In the `regex` crate, `\b{start-half}` and `\b{end-half}` are named assertions; the `{...}` part is not something that sits next to a plain `\b`. `\b{end-half}` is the half end-of-word boundary, and it goes after the pattern. `{end-half}\b` is not valid regex syntax: `{end-half}` would be a malformed repetition followed by an ordinary `\b`.

The implementation shows the old text was accurate. In `crates/regex/src/config.rs:316-330`, `into_word` wraps the pattern as `Hir::concat([Look::WordStartHalf{Unicode,Ascii}, self.hir, Look::WordEndHalf{Unicode,Ascii}])`. `Look::WordEndHalf*` is exactly what `\b{end-half}` parses to. The original sentence ("surrounding every pattern with `\b{start-half}` and `\b{end-half}`") describes that code correctly. The PR replaces correct documentation with a form that is both wrong and unusable: a user who copies it into a pattern gets a regex parse error. The body says "The feature itself works as intended," but the doc was already describing that behaviour correctly.

### The new roff source is broken in both the man page and `--help`

**crates/core/flags/defs.rs:7539**: the line was changed from `\fB\\b{end-half}\fP` to `\fB\{end-half}\b\fP`, which drops the escaping the line above (7538) uses.

- **Man page:** `\{` is the roff escape that opens a conditional block, and `\b` is roff's bracket-building escape, which takes the next character as a delimiter. So `\b\fP.` will be misparsed, and the rendered `rg.1` text will be garbled, not the intended `{end-half}\b`.
- **`rg --help`:** `crates/core/flags/doc/help.rs:254-258` strips `\fB` and `\fP` and then turns `\\` into `\`. Single backslashes pass through unchanged, so `rg --help` would print the literal `\{end-half}\b`, with a stray backslash before the brace.

Even if the new wording had been right, it needed to be written like line 7538 (`\fB\\b...\fP`, with the backslash doubled).

## Recommendation

I'd close this rather than request changes. The current text matches the implementation, so there is no mistake to fix.
