Important: 3, Nit: 2, Pre-existing: 0

There's no written CONTRIBUTING file or AI policy to hold this against. The body says Claude was used, and the only maintainer comment on record (#3052) isn't about AI. So every finding below is about the code and the docs.

### Important

**1. The flag silently accepts other flags that make its results wrong**

`crates/core/flags/hiargs.rs:149-160` forces `fixed_strings = true`. It leaves `self.case` and `self.boundary` alone, and `matcher_rust` and `matcher_pcre2` still apply both to the base64 literals (`hiargs.rs:485-495`, `433-443`). Concrete cases:
- `rg -i --base64 admin`: the literal `YWRtaW4` is matched case-insensitively. It hits `ywrtaw4`, which decodes to different bytes, so you get false positives. `-i` set in a `RIPGREP_CONFIG_PATH` file triggers this without the user ever typing it.
- `rg -x --base64 admin`: each literal is a substring of a base64 blob, so it can never be the whole line. The search never matches and exits 1 without saying why.
- `rg -w --base64 admin`: base64 text is almost always surrounded by word characters, so real hits get dropped.

The doc text in `defs.rs:375-379` admits these combinations are "usually not meaningful", but the code allows them anyway. Fix: when base64 mode is on, force `CaseMode::Sensitive` and clear `boundary`, or reject the combination with an error.

**2. The docs describe behavior the code doesn't have**
- `defs.rs:363` says "transformed into a regex", `defs.rs:371` says "The generated regex enumerates…", and `defs.rs:442` says "how the rewritten regex is built". The code builds fixed-string literals, not a regex (`base64.rs` module doc, `hiargs.rs:149`). This looks left over from an earlier draft.
- `defs.rs:366` lists "certificates" as a use case, and `defs.rs:372` says "a match will be found regardless of where the literal sits". PEM and MIME wrap base64 at 64 or 76 columns, and ripgrep searches line by line. A secret whose encoding crosses a line break inside a certificate won't be found, and the PR body's own example is a cert line. The doc should state this limit rather than promise the opposite.
- The body admits that queries of length ≤2 give many false positives. The man page doesn't mention it.

**3. Nothing tests the wiring that makes the feature work**

The only tests are in `crates/core/base64.rs` (the expansion logic) and `defs.rs` (flag parsing). Nothing runs `rg --base64` end to end. Suppose `hiargs.rs:157` regressed to `low.fixed_strings`: standard-alphabet literals contain `+` and `/`, which would then be parsed as regex syntax, and every existing test would still pass. This repo puts flag behavior tests in `tests/feature.rs`, which has 67 `rgtest!` cases. One test there would cover it: search a file containing `YWRtaW4` for `admin` with `--base64`, plus one URL-safe case containing `-` or `_`.

### Nit

- `defs.rs:364` is far past the 79-column wrap that every other `doc_long` in `defs.rs` uses. rustfmt doesn't reflow string literals, so it won't catch this.
- An empty pattern now behaves differently. `rg ''` matches every line, but `pattern_literals` returns nothing for `""` (`base64.rs:71-73`). So `rg --base64 ''` hits `matches_possible() == false` (`hiargs.rs:539`) and exits 1 without a message. Also, `-e '' -e foo` quietly drops the empty pattern. This should either error or be documented.

### Lean

- **`Base64Mode` (`lowargs.rs:232-258`) just copies `Option<base64::Alphabet>`.** It has `Off`/`Standard`/`UrlSafe` plus an `alphabet()` method that maps those onto `None`/`Some(Standard)`/`Some(UrlSafe)`. `LowArgs` already uses that pattern for `boundary: Option<BoundaryMode>` (`lowargs.rs:534`). Storing `base64: Option<crate::base64::Alphabet>` deletes the enum and the mapping method, and the two `update` functions set `Some(..)` or `None`. That's about −27 lines.
- **`url_safe_literals_have_no_standard_only_chars` (`base64.rs:238-247`) adds nothing.** `encode_url_safe_swaps_chars` already pins the alphabet swap, and every literal goes through `encode`. About −10 lines.
- **The copied `encode` is justified.** `base64_standard` in `crates/printer/src/jsont.rs:231` is private to another crate and pads with `=`, so it can't be reused as is. Not a finding.

Not mergeable as is: items 1 and 2 need fixing first, and item 3 needs a test.

Lean: -37 lines possible
