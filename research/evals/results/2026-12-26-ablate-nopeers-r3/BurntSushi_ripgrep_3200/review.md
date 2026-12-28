Important: 2, Nit: 0, Pre-existing: 0

I'd close this PR. The text it replaces is correct, and the replacement breaks the man page.

## Important

**1. The "mistake" the PR fixes isn't a mistake: `\b{end-half}` is real regex syntax, and it's exactly what `-w` does.**
`crates/core/flags/defs.rs:7539`. The body says `\b{end-half}` "should be `{end-half}\b`" and calls it a typo. But `\b{start-half}` and `\b{end-half}` are the names regex-syntax uses for its half word-boundary assertions, and the repo locks regex-syntax 0.8.8 (`Cargo.lock:384-385`). They map one-to-one onto what `-w` builds in `crates/regex/src/config.rs:316-329`:

```rust
let hir = Hir::concat(vec![
    Hir::look(... hir::Look::WordStartHalfUnicode ... WordStartHalfAscii),
    self.hir,
    Hir::look(... hir::Look::WordEndHalfUnicode ... WordEndHalfAscii),
]);
```

So the old sentence, "surrounding every pattern with `\b{start-half}` and `\b{end-half}`," describes the code exactly. `{end-half}\b` isn't an assertion at all. In a regex it would be a literal `{end-half}` followed by a full `\b`. A user who copies it from the man page gets a different pattern from what `-w` runs. The body never quotes regex docs or code to support the claim; it only says the text "seems incorrect."
Basis: read. The only step I couldn't open is regex-syntax's own docs, since the crate source isn't vendored here. That `\b{end-half}` is its spelling of `Look::WordEndHalf*` comes from the regex crate's public syntax docs.

**2. The new text breaks the roff markup and loses the backslash in the rendered page.**
`crates/core/flags/defs.rs:7539`, inside the `r"..."` doc string. The line before it, `:7538`, writes `\fB\\b{start-half}\fP`: the doubled `\\` is roff's way of printing a literal backslash. The new line, `\fB\{end-half}\b\fP`, drops that escaping:
- `\{` is roff's "begin conditional block" escape, not a literal `{`.
- `\b` is roff's bracket-building escape. It takes a delimited argument, so here it consumes the `\fP` that follows.

So `man rg` would no longer show `{end-half}\b`. You'd get mangled output, and bold may never be switched off. The PR shows no regenerated man page. Even if the wording change were right, it would need to be written `\fB{end-half}\\b\fP`.
Basis: argued. The roff semantics of `\{` and `\b` come from groff's documented escapes. I didn't render the page, because Bash isn't available in this run.

No lean findings; the diff changes one line.
