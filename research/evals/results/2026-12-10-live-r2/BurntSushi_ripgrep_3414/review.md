Important: 3, Nit: 4, Pre-existing: 0

**Important**

1. **The flag adds a feature ripgrep can already do through existing flags, and it's the most likely reason this gets closed.** The diff adds two new CLI flags, a new enum, a new module and docs (about 430 lines). All `--base64` does is turn each pattern into a list of literals and turn on `-F` (`crates/core/flags/hiargs.rs:149-161`). Users can get the same matcher today by generating those same literals outside ripgrep and running `rg -F -f <(script admin)`, because `Patterns::from_low_args` (`hiargs.rs:1042-1063`) already reads `-f` files and removes duplicates. The body links no issue or maintainer request, and `.github/ISSUE_TEMPLATE/feature_request.md` is the place to propose a new feature first. No written rule forbids this PR, so this is judgment and not a rule violation. *Holds if: no maintainer has asked for or approved a base64 search mode.*

2. **No test runs the new flags through the real command line, so a regression in `hiargs.rs` would pass.** Every new test stops before the code that uses the flag:
   - `crates/core/base64.rs:247-283` (`matches_every_alignment`) builds its own matcher with `.fixed_strings(true)` hard-coded.
   - `crates/core/flags/defs.rs` `test_base64` and `test_base64url` only check `LowArgs`.

   Concrete case: change the `true` at `hiargs.rs:158` back to `low.fixed_strings`. Every test still passes. But real searches break: the generated literals include `+` and `/` (some trailing-bit variants hit the 0x3e and 0x3f alphabet entries), and without `-F` a `+` is read as a regex quantifier. The repo tests flags end to end in `tests/feature.rs` using `rgtest!`. One test there that runs `rg --base64 <q>` on a file holding a base64 string, at a non-zero alignment and with a `+` or `/` in the match, would catch this.

3. **The flag's help text promises more than the code does.** All instances are in `crates/core/flags/defs.rs`, `Base64::doc_long` and `Base64Url::doc_long`:
   - It says "transformed into a regex", "The generated regex enumerates…" and "how the rewritten regex is built". The code builds no regex; it produces fixed-string literals (`base64.rs:47-62`).
   - "a match will be found regardless of where the literal sits", next to "certificates", is false for line-wrapped base64. PEM wraps at 64 columns and MIME at 76, and ripgrep matches line by line without `-U`. So a secret that crosses a line break in a certificate is never found. The PR body's own example is a certificate line.
   - "each pattern is read as a literal byte string" suggests any bytes can be searched. In fact patterns must be valid UTF-8 (`hiargs.rs:1019-1021` bails out otherwise), so a key containing non-UTF-8 bytes can't be searched for.

   Fix: describe it as a set of literals, and state the line-wrap and UTF-8 limits.

**Nit**

1. **`Base64Mode` repeats `base64::Alphabet`.** `lowargs.rs` already uses `Option<…>` to mean "off" (`boundary: Option<BoundaryMode>`). `args.base64: Option<base64::Alphabet>` would remove the `Base64Mode` enum and its `alphabet()` mapper (`lowargs.rs:232-258`), and `hiargs.rs:149` would just match on `low.base64`. That's about 25 lines gone.

2. **One test checks a property the program doesn't need.** `literals_are_unique` (`base64.rs:211-230`) asserts there are no duplicate literals, but the matcher works the same either way. The `Vec::with_capacity(264)` and `query.len() + 3` sizing at `base64.rs:73-76`, plus their comments, are tuning with no measurement behind it. A plain `Vec::new()` reads more easily.

3. **Line-boundary flags silently return nothing.** The docs warn about `-i` and `-w` but not `-x`. With `-x` set, for example from `RIPGREP_CONFIG_PATH`, `--base64` only matches lines that are exactly one literal, which in practice means zero results. Mention `-x` too, or say what `--base64` does to `boundary`.

4. **Small consistency items:**
   - The first lines of the module doc (`base64.rs:1-12`) describe how grep-regex works inside (`Hir::alternation` of `Hir::literal`). That's a guarantee this module doesn't make.
   - One `doc_long` line in `Base64` ("using the standard alphabet defined in RFC 4648 (with \fB+\fP…") runs past the 79-column wrap the other help text uses.
   - There's no CHANGELOG entry under `TBD`, while other PR-numbered entries do appear there.

Lean: -50 lines possible (Nits 1-2). Dropping the flags entirely in favour of `-F -f` (Important 1) would remove about 430 lines.

I would not merge this as it stands.
