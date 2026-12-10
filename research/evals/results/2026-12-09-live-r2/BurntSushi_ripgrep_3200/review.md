Important: 1, Nit: 0, Pre-existing: 0

Important findings:

1. **The PR replaces correct documentation with wrong documentation (`crates/core/flags/defs.rs:7539`).** I would close it for this reason.
   - The body says `\b{end-half}` is a typo for `{end-half}\b`. That's not true. `\b{end-half}` is a real regex-syntax look-around assertion. It's the mirror of `\b{start-half}`, which the same sentence already names.
   - `-w` is built from these two assertions. `crates/regex/src/config.rs:316-331` (`into_word`) wraps the pattern as `Look::WordStartHalf{Unicode,Ascii}` + pattern + `Look::WordEndHalf{Unicode,Ascii}`. `crates/regex/src/non_matching.rs:26-28` handles the same pair.
   - So the original line, "equivalent to surrounding every pattern with `\b{start-half}` and `\b{end-half}`", matches the code exactly.
   - The suggested `{end-half}\b` isn't valid regex syntax. Try `rg 'foo{end-half}\b'`: the `{end-half}` part is not a valid repetition operator, so it either errors out or does something unrelated to word boundaries.
   - The body's "the END of the pattern match aligns with a word boundary" is just what `\b{end-half}` means: it's a half-boundary assertion that sits after the match.
   - No case in the diff or the body shows the current text giving wrong output.

2. **The new roff source also renders badly**, even if the wording were right (same line, `defs.rs:7539`).
   - The rest of this help string writes a literal backslash as `\\b`; see `\fB\\b{start-half}\fP` on line 7538.
   - The new text uses a bare `\{` and `\b`. In roff, `\{` is a conditional-block escape and `\b` is the bracket-building escape. The man page would show garbage or swallow text instead of the intended characters.
   - I couldn't run the build, so I didn't render the man page. This point comes from the escaping pattern on line 7538.

Fix: drop the change. The current text is correct.

No AI-policy finding: `policy.md` lists no written rule. The only maintainer comment it quotes (#3052) is about grep compatibility, not AI use.

Not mergeable. I'd close it with a pointer to `crates/regex/src/config.rs:316`.
