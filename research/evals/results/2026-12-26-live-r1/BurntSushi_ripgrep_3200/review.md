Important: 1, Nit: 0, Pre-existing: 0

I'd close this PR. The man page text it changes was already correct, and the new text is wrong in two ways.

**Important**

1. **The "typo" being fixed is actually correct regex syntax, so the PR replaces correct docs with wrong ones.** See `crates/core/flags/defs.rs:7539`.
   - **What `-w` really does.** `crates/regex/src/config.rs:316-331` (`into_word`) wraps the pattern as `Look::WordStartHalf*`, then the pattern, then `Look::WordEndHalf*`.
   - **The old text named that exactly.** In the Rust `regex` crate, `\b{start-half}` and `\b{end-half}` are the literal names of those two assertions. `\b{...}` is one token with a braced argument. It does not mean "a word boundary followed by a quantifier."
   - **The body's reasoning is wrong.** It says `\b{end-half}` should be `{end-half}\b` "meaning the END of the pattern match aligns with a word boundary." The `end-half` inside the braces already says that. You can test this: `rg '\b{end-half}'` parses, and the proposed `{end-half}\b` is not valid syntax for any assertion.
   - **The new roff is also broken.** The old line escapes the backslash as `\\b`, the same way line 7538 does, so it renders as `\b`. The new line writes `\fB\{end-half}\b\fP`, where `\{` is groff's begin-conditional escape and `\b` is its bracket-building escape. The rendered man page would lose the backslash and could garble the text after it.
   - **The two lines no longer match.** Line 7538 still says `\\b{start-half}`. The change only flips the second half, so the sentence now pairs two different notations.
   - **Fix:** drop the change. If the notation is confusing, a better change would add a pointer to the regex crate's docs for `\b{start-half}`/`\b{end-half}`.

There's no CONTRIBUTING file or written AI policy to quote. `policy.md` lists only one maintainer comment (#3052), and it's about grep compatibility, not AI use, so there are no rule findings.

Would not merge.
