Important: 2, Nit: 0, Pre-existing: 0

I'd close this PR. The original man page text is correct, and the new text is wrong both as regex syntax and as roff.

### Important: the change replaces correct regex syntax with incorrect text

**1. `crates/core/flags/defs.rs:7539`: `\{end-half}\b` is not the regex that `-w` applies.**

The body says `\b{end-half}` "should be `{end-half}\b`" because the end of the match must sit on a word boundary. But `\b{end-half}` is a single assertion in the `regex` crate's syntax (half of `\b{end}`, added in regex 1.10). It is not a `\b` followed by a literal `{end-half}`. The repo pins `regex` 1.12.2 and `regex-syntax` 0.8.8 (`Cargo.lock:361-385`).

The code shows the old doc describes the implementation exactly. `crates/regex/src/config.rs:316-329` (`into_word`) builds:
```
Hir::concat(vec![
    Hir::look(... hir::Look::WordStartHalfUnicode / WordStartHalfAscii),
    self.hir,
    Hir::look(... hir::Look::WordEndHalfUnicode / WordEndHalfAscii),
])
```
That is the pattern wrapped in `\b{start-half}` … `\b{end-half}`, which is what the doc said before this PR. `crates/regex/src/non_matching.rs:26-28` handles the same two `Look` variants.

Read as a regex, the new text is wrong. `\{` is an escaped literal `{`, so `\{end-half}\b` matches the literal string `{end-half}` followed by a word boundary. A user who copies the doc's "equivalent" form to reproduce `-w` by hand, e.g. `rg 'foo\{end-half}\b'`, would search for `foo{end-half}`, which is not what `rg -w foo` does.

The PR also doesn't name the error it claims to fix. The original line already describes the end of the match lining up with a boundary.

Basis: argued. One step is inferred: that `\b{end-half}` is the `regex-syntax` 0.8 spelling of `Look::WordEndHalf*`. That comes from the crate's documented syntax; I didn't open the crate source here. The `into_word` construction and the line in the diff are read.

**2. `crates/core/flags/defs.rs:7539`: the new text drops the roff escaping its peer line uses, so the man page renders garbled.**

This string is roff source. The line above it, `defs.rs:7538`, writes `\fB\\b{start-half}\fP` and doubles the backslash so the man page shows a literal `\b`. The new line writes `\fB\{end-half}\b\fP` with single backslashes. In roff, `\{` opens a conditional block and `\b` starts the bracket-building escape (`\b'…'`). Neither prints a literal backslash, so `man rg` would not show the text the PR intends, even if that text were right.

Basis: argued. I compared the escaping with line 7538 by reading it. I couldn't run the man-page generation or `man` to see the rendered output, because shell access was denied in this session.

### Resolution

The fix is to drop the PR. No change is needed at `defs.rs:7539`.
