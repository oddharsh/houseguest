Important: 2, Nit: 0, Pre-existing: 0

I'd close this PR. The original text was correct, and the change breaks both the man page and `--help`.

### Important

**1. The documented behavior was already right. The PR swaps valid regex syntax for invalid syntax.**
`crates/core/flags/defs.rs:7539` changes `\b{end-half}` to `{end-half}\b`.
- In the regex crate, `\b{end-half}` is the name of an assertion: a "half" word boundary that checks only the end side. The `{end-half}` part qualifies the `\b`; it isn't a separate token, and it doesn't mark which side of the match it sits on.
- The old text matches what the code does. `crates/regex/src/config.rs:318-328` wraps the pattern as `concat[Look::WordStartHalf*, hir, Look::WordEndHalf*]`. Those two lookarounds are exactly `\b{start-half}` and `\b{end-half}`.
- `{end-half}\b` isn't regex syntax for anything. As a pattern, `{` would be a literal brace or a repetition error, followed by a full `\b`.
- The PR body's reasoning ("`\b{end-half}` should be `{end-half}\b` meaning the END of the pattern match aligns with a word boundary") reads the name as describing a position. It actually names the assertion. So there's no doc bug to fix.
- Case: if a user follows the new docs and writes `rg 'foo{end-half}\b'`, they don't get `-w` behavior. If they write `rg 'foo\b{end-half}'`, which the old docs described, they do.

Basis: read (`crates/regex/src/config.rs:318-328`; the meaning of the regex-syntax `\b{end-half}` comes from the regex crate's documented syntax, not from a line in this repo)

**2. The new escaping is broken roff, and it also leaks into `--help`.**
`crates/core/flags/defs.rs:7539`: `and \fB\{end-half}\b\fP.`
- This string goes into the man page as roff. The file escapes a literal backslash as `\\`; see line 7538, `\fB\\b{start-half}\fP`. The new line drops that escape in two places:
  - `\{` is roff's conditional-block-begin escape.
  - `\b` is roff's bracket-building escape (`\b'...'`). Here it would swallow the following `\fP` as its delimiter.
- So `man rg` will render this line mangled, or emit groff warnings.
- In `rg --help`, `crates/core/flags/doc/help.rs:254-258` strips only `\fB`, `\fI`, `\fP`, `\-` and `\\`. The help text will therefore print the literal string `\{end-half}\b`, stray backslash included.
- Line 7538 still uses `\\b{...}`, so the two halves of the sentence are now written in different notations.

Basis: read (`crates/core/flags/defs.rs:7538-7539`, `crates/core/flags/doc/help.rs:254-258`; how groff renders `\{` and `\b` is argued from roff semantics, not run)

### Note on the body

The title says "Fix mistake in man page", but nothing in the repo supports the claim that there's a mistake. Both the implementation at `config.rs:318-328` and the half-boundary assertions it uses back the original wording. The right outcome is to leave line 7539 as it was.
