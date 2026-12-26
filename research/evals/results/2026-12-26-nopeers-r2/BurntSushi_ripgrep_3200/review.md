Important: 2, Nit: 0, Pre-existing: 0

### Important

**1. The fix changes a correct statement into a wrong one, because the premise is mistaken.** `crates/core/flags/defs.rs:7539`

- The body says `\b{end-half}` "should be `{end-half}\b`" and that the original "seems like a typo." It isn't a typo.
- `\b{start-half}` and `\b{end-half}` are the actual names of two `regex` crate assertions. Each is written as `\b` followed by a `{...}` modifier, just like `\b{start}` and `\b{end}`. `\b{end-half}` already means "the end of the match sits on a word boundary," which is what the body wants the doc to say.
- `-w` is built from exactly these two assertions. `crates/regex/src/config.rs:316-329` (`into_word`) wraps the pattern as `Hir::concat([Look::WordStartHalf{Unicode,Ascii}, self.hir, Look::WordEndHalf{Unicode,Ascii}])`. Those are the HIR forms of `\b{start-half}` and `\b{end-half}`, so the original man page text described the implementation word for word.
- `{end-half}\b` is not that assertion. Passing `-e 'foo{end-half}\b'` to rg would either be a regex parse error or be read as a literal or repetition followed by a plain `\b`. Either way it is not equivalent to what `-w` does, so the new doc tells users something false.
- The body says "the feature itself works as intended." The change isn't correcting a factual error in the doc; it rests on a misreading of the syntax.

Basis: argued. The `into_word` construction is read at `config.rs:316-329`. The `regex` syntax names `\b{start-half}` and `\b{end-half}` come from regex-syntax's documented syntax. I couldn't open the vendored crate in this offline sandbox, so I didn't confirm them against its source.

**2. The new roff escaping is malformed and would garble the rendered man page.** `crates/core/flags/defs.rs:7539`

- This text is roff source. The unchanged line 7538 writes `\fB\\b{start-half}\fP`: the `\\` renders as a literal backslash, so the reader sees `\b{start-half}` in bold.
- The new line writes `\fB\{end-half}\b\fP`. In roff, `\{` is the escape that opens a conditional block, and `\b` is the bracket-building escape, which expects a delimited argument such as `\b'...'`.
- So `man rg` would not show the literal `{end-half}\b`. You'd get a dropped or misparsed brace and a `\b` escape consuming `\fP`. That can leave the bold font switched on for the rest of the paragraph. To print the intended text it would need `\\b` the way line 7538 does.
- This is moot once finding 1 is accepted, because the line should go back to `\fB\\b{end-half}\fP`. It's listed separately because the same mistake would break any version of this edit.

Basis: argued. The escape forms on lines 7538 and 7539 are read from the diff. The roff meaning of `\{` and `\b` comes from groff semantics, and I didn't render the page to confirm.

I wouldn't merge this. The original documentation is correct, and the right outcome is to close the PR with a pointer to the `regex` crate's `\b{end-half}` syntax.
