I confirmed that `-w` adds the `\b{start-half}` / `\b{end-half}` look-arounds around the pattern, which means the change is wrong. Here's the review.

Important: 1, Nit: 0, Pre-existing: 0

### Important

**1. The man page "fix" adds an error to text that was already correct**

At `crates/core/flags/defs.rs:7539`, `\b{end-half}` is not a typo. It is the name of one regex assertion, a "half word boundary at the end", in the same family as `\b{start-half}`. The `{end-half}` part is a modifier of `\b`, not a pattern that comes before it. The code that implements `-w` does exactly what the old text says. `crates/regex/src/config.rs:316-330` (`into_word`) builds:

```
concat([Look::WordStartHalf{Unicode,Ascii}, self.hir, Look::WordEndHalf{Unicode,Ascii}])
```

That is `\b{start-half}` + pattern + `\b{end-half}`, word for word what the old sentence said. A user can type `\b{end-half}` into an rg pattern and it works.

The new text, `{end-half}\b`, means something different. A user who copies it into a pattern gets a literal `{end-half}` (or a repetition parse error) followed by a full `\b`. That is not what `-w` does.

The body's premise is "`\b{end-half}` should be `{end-half}\b` meaning the END of the pattern match aligns with a word boundary". That is the factual error the whole change rests on. The original wording already means that.

**2. The new roff markup also renders wrong**

Separately, in the same line (`defs.rs:7539`), the new string drops the doubled backslash that the line above uses (`\fB\\b{start-half}\fP`). Since this is a Rust raw string fed to roff, `\fB\{end-half}\b\fP` hands roff a `\{` escape (begins a conditional block) and a `\b` escape (bracket-building function, which expects a quoted argument). So even someone who agreed with the wording would get a broken man page. The line no longer matches the escaping convention used one line above.

The PR should be closed. The behavior and the docs already agree, and there's nothing to fix here.

I would not merge this.
