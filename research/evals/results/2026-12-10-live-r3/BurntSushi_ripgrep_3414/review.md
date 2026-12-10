Important: 1, Nit: 4, Pre-existing: 0

This adds an unrequested flag to a project that takes few new features. No written rule requires an issue first, so that isn't listed as a finding, but it's the most likely reason this gets closed. Looking only at the code, I'd request changes and wouldn't merge it as is.

### Important

**1. Nothing tests that `--base64` actually forces fixed-strings matching end to end.**
- **Where:** `crates/core/flags/hiargs.rs:149-161` is the only place `--base64` turns on `-F`. It does this by passing a local `fixed_strings` into `HiArgs` (line 290).
- **What the tests cover:** `base64.rs::matches_every_alignment` builds its own `RegexMatcherBuilder` with `.fixed_strings(true)` hard-coded. `test_base64`/`test_base64url` in `defs.rs` only check how `LowArgs` parses the flags.
- **Why that's a gap:** if line 290 went back to `low.fixed_strings`, every unit test would still pass. But each expanded literal would then be parsed as a regex. `+` from the standard alphabet would act as a quantifier, so `rg --base64 '?'` would silently report wrong matches or fail to compile.
- **How the repo does it:** user-facing search features get an `rgtest!` case in `tests/feature.rs`.
- **Fix:** add one `rgtest!` that runs `rg --base64 admin` against a fixture containing `...a3ViZS1hZG1pbj...` and checks the output. Add a second for `--base64url` on input whose encoding contains `-`/`_`.

### Nit

1. **`-i` and `-w`/`-x` still apply and silently give wrong results.**
   - `--ignore-case` set in a `RIPGREP_CONFIG_PATH` file makes `rg --base64 admin` also match `ywrtaw4`.
   - `-w` drops nearly every match inside a base64 blob.
   - The docs at `defs.rs:376-379` admit this is "usually not meaningful." Since `hiargs.rs` already overrides `fixed_strings`, it could force `CaseMode::Sensitive` and clear `boundary` in the same `match` arm.

2. **The flag docs describe a regex the code never builds.**
   - `defs.rs` doc_long says each pattern is "transformed into a regex" and refers to "The generated regex enumerates...". `Base64Url`'s doc says "the rewritten regex". The code emits fixed-string literals.
   - The line "using the standard alphabet defined in RFC 4648 (with \fB+\fP and \fB/\fP). This is useful for searching for" runs past the 79 columns every other doc_long line keeps to.
   - "Treated as a literal byte string" also overstates things. `Patterns::from_low_args` (`hiargs.rs:1019-1020`) and `grep::cli::patterns_from_reader` reject non-UTF-8 input, so there's no way to search for arbitrary bytes.

3. **`rg --base64 ''` returns nothing.**
   - `base64.rs:71-73` maps an empty query to zero literals. `matches_possible()` (`hiargs.rs:539`) then returns false and rg exits 1 with no output.
   - Without `--base64`, an empty pattern matches every line. With `-v`, the result flips to printing everything.
   - Either keep `""` as a literal or say in the docs why it's dropped.

4. **The PR body's account of the encoder doesn't match the code.**
   - The body says Claude Code "wrote the base64-encoder" and that `base64_standard` "could not be reused."
   - `base64.rs::encode` is a line-for-line copy of `crates/printer/src/jsont.rs:231-271`, with the `=` pushes removed and the alphabet passed in as a parameter.
   - Say it was copied from `jsont.rs`. That's more accurate and easier to review than the current wording.

### Lean
- **Two enums where one would do.** `Base64Mode` in `lowargs.rs` (3 variants plus the `alphabet()` converter, about 28 lines) wraps `base64::Alphabet` one-to-one. `LowArgs` already stores optional modes as `Option<_>` (`boundary: Option<BoundaryMode>`, `lowargs.rs`). Store `base64: Option<base64::Alphabet>` instead, then set `Some(Alphabet::Standard)`/`None` in the two `update`s and `match low.base64 { None => …, Some(alphabet) => … }` in `hiargs.rs`. That deletes `Base64Mode` and `alphabet()`, and the tests assert `None`/`Some(..)` instead.
- **Remove the redundant uniqueness test.** `base64.rs::literals_are_unique` (about 19 lines) asserts something the type comment at line 66-67 already claims. It guards nothing a user can see, since the matcher handles duplicate literals anyway.

Lean: -45 lines possible
