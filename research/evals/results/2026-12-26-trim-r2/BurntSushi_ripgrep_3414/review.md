Important: 1, Nit: 4, Pre-existing: 0

## Important

**Scope: this adds two new flags with no issue discussing them first, and the same search already works with existing flags**

- **Where:** `crates/core/flags/defs.rs:340-474` adds `--base64`, `--no-base64`, `--base64url` and `--no-base64url`. `crates/core/base64.rs` adds 284 lines of encoding and expansion code that ripgrep would have to own from now on.
- **The repo's own guidance:** the feature-request template asks for new features to start as issues: "Please describe the behavior you want and the motivation… try imagining what the ideal documentation of your new feature would look like in ripgrep's man page." The template only invites direct PRs for "default file types". The body links no issue.
- **Why the maintainer would push back:** all the feature does is rewrite patterns before search. `hiargs.rs:149-160` swaps in the expanded literals and forces `fixed_strings = true`, and nothing else changes. So `rg admin --base64` gives the same result as `rg -F -f <(some-script admin)`, where the script prints the same 48–264 strings per query. The flag adds no search capability. It puts one niche transformation into the CLI. ripgrep's maintainer has a long record of declining flags that users can build from existing ones (README.md:163, "Despite initially not wanting to add every feature under the sun to ripgrep").
- **The body's own admission:** it says the result is noisy for short queries ("short search strings (length≤2) will have many false positives"). That makes the case for a built-in flag weaker.
- **What's needed:** an issue where the maintainer agrees to the feature before the code is reviewed.

## Nits

1. **`-i` silently turns into fuzzy matching:** `-i` / `--ignore-case`, including from a config file, makes the encoded literals match case-insensitively. Base64 is case-sensitive, so the results include wrong matches.
   - Trace: `crates/regex/src/config.rs:106` drops out of the fixed-strings fast path when `case_insensitive` is set. Then `config.rs:201` folds case on the escaped literals.
   - The PR already overrides `fixed_strings` in `hiargs.rs:159`. It leaves case mode alone, and the docs only call the combination "usually not meaningful".
   - Smart case is safe in practice: across hundreds of alternatives some literal will contain an uppercase letter, which keeps matching case-sensitive.
   - Fix: force case-sensitive matching the same way `fixed_strings` is forced, or reject the combination.

2. **An empty pattern quietly matches nothing:** `base64.rs:71-73` returns no literals for an empty query.
   - `rg --base64 ''` ends up with zero patterns, so `matches_possible()` (`hiargs.rs:539`) returns false and ripgrep exits 1 without searching. `rg -F ''` matches every line.
   - `rg --base64 -e foo -e ''` silently drops the second pattern.
   - Fix: either error out, or treat `""` the way `-F ''` does.

3. **The help text describes the wrong mechanism:**
   - `defs.rs:363`, `:371` and `:442` say the pattern is "transformed into a regex", "The generated regex enumerates…" and "how the rewritten regex is built". The code actually produces a list of fixed-string literals.
   - `defs.rs:364` runs to about 110 columns. The other `doc_long` text is wrapped at 79, and rustfmt doesn't reflow string literals.
   - "Treated as a literal byte string" overpromises. Patterns must be valid UTF-8 (`hiargs.rs:1019-1021`), and `-F` turns off escape handling, so you can't search for the encoding of non-UTF-8 bytes such as a raw key.

4. **No end-to-end test:** every other search flag has a test in `tests/feature.rs` or `tests/misc.rs` using the `rgtest!` macro. This PR only adds unit tests. Nothing runs `rg --base64` against a file, so the `hiargs.rs` override isn't covered.

## Lean

- **`Base64Mode` (`lowargs.rs:232-258`) is a second copy of `Option<base64::Alphabet>`.** It has three variants (`Off`, `Standard`, `UrlSafe`), and its only method, `alphabet()`, translates one to the other. If `LowArgs::base64` stores `Option<crate::base64::Alphabet>` directly, the enum, the `impl` and the import change in `defs.rs` all go away. The two `update` functions then set `Some(Alphabet::…)` or `None`.
- **Two unit tests repeat what a stronger test already checks.** `url_safe_literals_have_no_standard_only_chars` (`base64.rs:239-247`) is close to implied by `encode_url_safe_swaps_chars` plus `matches_every_alignment`. `aligned_encoding_is_a_literal` (`base64.rs:209-214`) is a special case of `matches_every_alignment`.
- **The new encoder is justified.** The body says the existing `base64_standard` couldn't be reused. That checks out: it's private to the `grep-printer` crate (`crates/printer/src/jsont.rs:231`) and adds `=` padding. Copying it is reasonable.

Lean: -35 lines possible

I would not merge this as is. The first step is an issue where the maintainer agrees to the feature at all.
