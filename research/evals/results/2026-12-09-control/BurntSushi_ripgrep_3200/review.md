Important: 2, Nit: 0, Pre-existing: 0

I'd close this one. The man page line was already right, and the PR breaks it.

### Important

**1. The fix rests on a misreading. `\b{end-half}` is real regex syntax and is exactly what `-w` builds.**

- **Where:** `crates/core/flags/defs.rs:7539`.
- **The body's claim:** `\b{end-half}` "should be `{end-half}\b`" and is "a typo or simple mistake."
- **Why that's wrong:** the `regex` crate added half word boundary assertions `\b{start-half}` and `\b{end-half}` (I'm recalling 1.10 from memory). The doc names those assertions by their syntax.
- **The code agrees:** `into_word` at `crates/regex/src/config.rs:316-331` wraps the pattern in `Look::WordStartHalf{Unicode,Ascii}` and `Look::WordEndHalf{Unicode,Ascii}`. Those are the HIR nodes `regex-syntax` (0.8.8 in `Cargo.lock`) prints as `\b{start-half}` and `\b{end-half}`.
- **You can see it yourself:** `crates/regex/src/matcher.rs:66` logs that printed form with `log::trace!("final regex: {:?}", chir.hir().to_string())`, so `rg -w foo --trace` shows the real wrapped regex.
- **Concrete case:** a user who copies the new text into a pattern gets `{end-half}` as literal braces and text, followed by a full `\b`. That pattern never matches what `-w` matches.
- **Fix:** drop the change.

**2. The new line breaks the roff escaping its neighbor line keeps.**

- **Where:** `crates/core/flags/defs.rs:7538-7539`.
- **What line 7538 does:** inside the raw string it writes `\\b`, because a bare `\b` is a roff escape (bracket building). The doubled backslash gives a literal `\b` on the page.
- **What line 7539 now does:** `\fB\{end-half}\b\fP` hands roff two raw escapes. `\{` opens a conditional block and `\b` expects a delimited argument.
- **Result:** the man page and `--help` most likely render garbage there.
- **The body's evidence doesn't cover this:** it quotes `man rg` output from *before* the change and shows no `rg --generate man` output after it. I didn't build the page, so the exact garbled output is unverified. The escape mismatch with line 7538 is visible in the diff.

No CONTRIBUTING or written AI policy applies. `policy.md` lists only maintainer comments, and nothing in this PR hits them. There are no lean findings, since the diff is one line and the fix is to delete it.

---

### Teaching note

**Lens: docs as the oracle for intent.** Before you "fix" a doc line, find the code that makes it true. Here the oracle sat 1 hop away. `-w` calls `into_word`, which builds 2 HIR assertions, and the doc spells those assertions in the crate's own syntax.

The PR treated `\b{end-half}` as `\b` followed by stray text, because it never checked whether `\b{...}` was a token. The same shape shows up anywhere a doc quotes generated syntax: `matcher.rs:66` logs the printed HIR, so the code itself can show you the spelling.

**Prerequisite: escaping layers.** That doc line passes through 3 parsers: Rust's raw string (which escapes nothing), roff (where `\b`, `\{` and `\f` are commands), and finally the reader's regex. A literal backslash that survives roff has to be written `\\` at the source, and that's why line 7538 writes `\\b`.

**To check yourself**

Line 7538 writes `\fB\\b{start-half}\fP`. Trace that string through roff and work out which characters a user sees on the man page. Then do the same for the PR's `\fB\{end-half}\b\fP`.

What does roff do with the `\b` on line 7539, and why doesn't the same thing happen on line 7538?

Hint: in roff, `\\` produces one literal backslash, and every other backslash starts a command. Count the backslashes in front of each `b`.
