Important: 2, Nit: 0, Pre-existing: 0

I'd close this. The text the PR changes was already correct, and the replacement is both wrong and malformed markup.

### Important

**1. The PR changes documentation that was correct, based on a misreading of regex syntax.** `crates/core/flags/defs.rs:7539`
- `\b{end-half}` is a single regex assertion: the "end half" word boundary in regex-syntax. It is not `\b` followed by a literal `{end-half}`. Surrounding a pattern `P` with `\b{start-half}` and `\b{end-half}` means `\b{start-half}P\b{end-half}`. That is exactly what `-w` does.
- The code shows this at `crates/regex/src/config.rs:316-329`. `into_word()` builds `Hir::concat([Look::WordStartHalf{Unicode,Ascii}, self.hir, Look::WordEndHalf{Unicode,Ascii}])`.
- The body says "`\b{end-half}` should be `{end-half}\b` meaning the END of the pattern match aligns with a word boundary." That claim is false. Under the new text, a reader who builds the equivalent regex by hand gets `\b{start-half}P{end-half}\b`. That requires the literal text `{end-half}` after every match, so `rg '\b{start-half}foo{end-half}\b'` won't match `foo bar`, while `rg -w foo` will.
- Fix: revert. The original line was correct.

**2. The new line breaks the escaping that every other backslash in these docs uses.** `crates/core/flags/defs.rs:7539`
- The other backslashes in this doc text are written as `\\` (see line 7538, `\fB\\b{start-half}\fP`). The man renderer passes them to roff, and `crates/core/flags/doc/help.rs:258` turns `\\` back into `\` for `--help`. The new `\fB\{end-half}\b\fP` uses single backslashes, which breaks both outputs:
  - **Man page:** roff treats `\{` as the start of a conditional block and `\b` as the bracket-building escape (it expects `\b'…'`). The rendered `man rg` line comes out garbled or empty, and the `\{` may unbalance later conditionals.
  - **`rg --help`:** nothing rewrites single backslashes, so it prints `\{end-half}\b` verbatim. Read as regex, that is an escaped literal `{`, the text `end-half}`, then `\b`.
- There's no evidence the contributor ran `rg --generate man | man -l -` or `rg --help` after the change. The body quotes the man output from before the change, not after.
- Fix: same as finding 1, revert.

Lean: there's nothing to trim beyond reverting. The diff is one line and it shouldn't land.
