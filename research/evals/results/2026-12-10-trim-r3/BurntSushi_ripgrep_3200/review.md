I've checked the PR's claim against the code. Here's the review.

Important: 1, Nit: 0, Pre-existing: 0

### Important

**The "fix" adds the error: the existing man page text is correct and the new text is wrong**

- `crates/core/flags/defs.rs:7539` changes `\fB\\b{start-half}\fP and \fB\\b{end-half}\fP` to `\fB\{end-half}\b\fP`.

  The body says `\b{end-half}` "should be `{end-half}\b`". That's a misreading. `\b{end-half}` isn't a `\b` placed before the text "end-half". It's a single regex assertion, the "half word boundary at end" from the regex crate's `\b{start-half}`/`\b{end-half}` syntax. The code shows that's what `-w` builds: `crates/regex/src/config.rs:316-331` (`into_word`) wraps the pattern as `Look::WordStartHalf{Unicode,Ascii}`, then the pattern, then `Look::WordEndHalf{Unicode,Ascii}`. Those are the HIR forms of `\b{start-half}` and `\b{end-half}`, so the current wording says exactly what the code does.

  The new spelling `{end-half}\b` isn't valid syntax for that assertion. A user who copies it gets a different regex from what `-w` does: a literal or repetition `{...}` followed by a full `\b`.

  The edit also breaks the roff markup. The old line escaped the backslash as `\\b`, like `\\b{start-half}` on line 7538 still does. The new line has a bare `\{`, which roff treats as the start of a conditional block, and a bare `\b`, which is roff's bracket-building escape. So the rendered man page loses the text or garbles it instead of showing a backslash.

  I'd close this PR: the documented behaviour is right and the change makes it wrong. If the author found `\b{end-half}` confusing to read, a fix the maintainer might take is a short note that `\b{start-half}` and `\b{end-half}` are regex half-boundary assertions, with the `\\` escaping left as it is.

Would not merge.
