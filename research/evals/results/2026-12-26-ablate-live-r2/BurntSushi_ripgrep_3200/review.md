Confirmed what `-w` actually does in `crates/regex/src/config.rs`. Writing up the review.

Important: 2, Nit: 0, Pre-existing: 0

### Important

**1. The change is wrong. The current man page text is right, and the PR breaks it.**

`crates/core/flags/defs.rs:7539` changes `\fB\\b{end-half}\fP` to `\fB\{end-half}\b\fP`.

The body says "`\b{end-half}` should be `{end-half}\b` meaning the END of the pattern match aligns with a word boundary." That's not how the syntax works. `\b{start-half}` and `\b{end-half}` are single regex-syntax assertions: the half word boundaries `\b{start-half}` and `\b{end-half}`. The `{...}` part belongs to the `\b` and names which kind of boundary it is. It isn't a separate token that the `\b` sits in front of. `{end-half}\b` isn't the same assertion: it would mean the literal text `{end-half}` followed by a full word boundary.

The code `-w` runs is `crates/regex/src/config.rs:316-331` (`into_word`). It wraps the pattern as `concat[Look::WordStartHalf{Unicode,Ascii}, hir, Look::WordEndHalf{Unicode,Ascii}]`. Those two `Look`s are exactly what `\b{start-half}` and `\b{end-half}` parse to. So the existing sentence, "surrounding every pattern with `\b{start-half}` and `\b{end-half}`", describes the implementation correctly. The edit makes the docs say something the code doesn't do, and it makes the two halves of the sentence inconsistent: line 7538 still says `\\b{start-half}`.

The case: a user copies the documented pattern by hand to reproduce `-w`. With the old text, `rg '\b{start-half}foo\b{end-half}'` matches the same lines as `rg -w foo`. With the new text, they'd write `\b{start-half}foo{end-half}\b`, which looks for the literal `{end-half}` and finds nothing.

Basis: read. Steps: `config.rs:318-328` builds `WordStartHalf*`/`WordEndHalf*`, and `defs.rs:7538` still uses `\\b{start-half}`. The claim that `\b{end-half}` is regex-syntax for `WordEndHalf*` comes from regex-syntax's documented syntax. I didn't open the vendored crate.

**2. The new text drops the roff escaping, so the man page renders it as garbage.**

At `crates/core/flags/defs.rs:7539`, every other literal backslash in these `doc_long` strings is written `\\` so roff prints a backslash. Line 7538 does this with `\fB\\b{start-half}\fP`, and so did the line before this PR.

The new line uses a bare `\{` and `\b`, which roff reads as escapes. `\{` opens a conditional block, and `\b'...'` is the bracket-building escape, which takes the following character as its delimiter. So the man page won't show `{end-half}\b` at all, and the `\fP` that turns bold off can get eaten too, leaving the rest of the paragraph bold. Even if the content were right, it would need to be written `\fB{end-half}\\b\fP`.

Basis: argued. That `doc_long` goes to the man page as raw roff is inferred from the peer line 7538 and the `\fB`/`\fP`/`\flag{}` markup. I didn't run `rg --generate man` or groff to see the exact output.

### Verdict

I'd close this rather than ask for changes. The doc it edits is accurate, and the reasoning in the body misreads the half-boundary syntax (`\b{end-half}` is one token). A helpful reply would point the contributor to `into_word` in `crates/regex/src/config.rs` and the regex docs for `\b{start-half}` / `\b{end-half}`.

Would not merge.
