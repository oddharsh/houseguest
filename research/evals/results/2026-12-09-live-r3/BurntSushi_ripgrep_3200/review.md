Important: 2, Nit: 0, Pre-existing: 0

I'd close this. The current man page text is correct, and the "fix" changes it to something wrong.

**Important**

1. **The PR changes documentation that is correct and matches the code.** In `crates/core/flags/defs.rs:7539`, `\b{end-half}` is real regex syntax, not a typo. The repo pins regex-syntax 0.8.8 (`Cargo.lock:384-385`), and the 0.8 line supports `\b{start-half}` and `\b{end-half}` as half-word-boundary assertions. `-w` is built from exactly those two assertions: `crates/regex/src/config.rs:316-331` (`into_word`) puts `hir::Look::WordStartHalf{Unicode,Ascii}` before the pattern and `hir::Look::WordEndHalf{Unicode,Ascii}` after it. `crates/regex/src/non_matching.rs:26-28` handles the same pair. So the original sentence describes what the code does, token for token. The proposed `{end-half}\b` doesn't exist as syntax. A user who pastes it into `rg` gets a pattern where `{end-half}` is either a repetition error or literal text, followed by a full `\b`. That's a different meaning from what `-w` does.
   - The body's claim is "`\b{end-half}` should be `{end-half}\b` meaning the END of the pattern match aligns with a word boundary." That misreads the syntax. The `{…}` after `\b` names which kind of boundary it is, and doesn't mark a position. The body names no factual error that the current text depends on, so there's nothing here to fix.

2. **The new text also breaks the roff markup**, even setting the meaning aside. This is a raw string (`r"`) that gets rendered as roff. The line above, `defs.rs:7538`, writes `\fB\\b{start-half}\fP`, because roff needs `\\` to print a literal backslash. The new line `\fB\{end-half}\b\fP` emits a bare `\{`, which is troff's conditional-block escape, and a bare `\b`, which is troff's bracket-building escape. Neither renders as the intended characters. The two neighbouring lines now use different escaping as well. This is moot once finding 1 is accepted, since the line should simply stay as it was.

No lean findings: it's a one-line diff, and the right change is to revert it.
