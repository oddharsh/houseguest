Important: 2, Nit: 0, Pre-existing: 0

I'd close this PR. The man page text it changes is correct as written. The replacement is wrong about the regex, and it also breaks the roff markup.

**Important: the old text is correct, and the new text describes regex syntax that doesn't exist**

- `crates/core/flags/defs.rs:7539`: the PR rests on the idea that `\b{end-half}` is a typo for `{end-half}\b`. It isn't a typo.
  - `\b{start-half}` and `\b{end-half}` are both real assertions in regex-syntax 0.8. The repo pins that crate in `Cargo.lock:384-385` (`name = "regex-syntax"`, `version = "0.8.8"`).
  - The `-w` code builds exactly those two assertions. `crates/regex/src/config.rs:316-329` (`into_word`) wraps the pattern in `Look::WordStartHalfUnicode/Ascii` on the left and `Look::WordEndHalfUnicode/Ascii` on the right. Those are the HIR forms of `\b{start-half}` and `\b{end-half}`.
  - In this syntax, the `\b{...}` prefix names the kind of boundary. The word after it says which side of the word the boundary is on; it is not an ordering rule.
  - `{end-half}\b` is not a half-boundary assertion. In the regex crate it would be a repetition or parse error, or literal text. A user who followed the new man page by writing `foo{end-half}\b` would not get what `-w` does.
  - The body's own claim that "the feature itself works as intended" fits only the old text.

  Basis: read. One step is from my knowledge of regex-syntax 0.8, not from a file in the repo: that `\b{end-half}` is valid syntax that maps to `WordEndHalf*`. I couldn't run a parse check here.

**Important: the replacement breaks the roff escaping**

- `crates/core/flags/defs.rs:7539`: the help text is a raw string (`r"`), so its backslashes go straight into roff. Every other backslash here follows the file's own rule and is written doubled: `\fB\\b{start-half}\fP` at `:7538`, and `\fB\\b\fP` / `\fB\\B\fP` at `:4927`.
  - The new `\fB\{end-half}\b\fP` uses single backslashes.
  - In roff, `\{` opens a conditional block and `\b` is the bracket-building escape. So the man page would not show `{end-half}\b`; it would show broken output or drop text.
  - Even if the wording change were right, it would need to be written `\fB{end-half}\\b\fP`.

  Basis: read. The roff meaning of `\{` and `\b` comes from groff's escape rules; I didn't render the page.

Not a finding: the policy sweep shows no written AI policy, and the body contains no instructions aimed at the reviewer.

I would not merge this. The current text matches `config.rs:316-329`, so nothing needs to change.
