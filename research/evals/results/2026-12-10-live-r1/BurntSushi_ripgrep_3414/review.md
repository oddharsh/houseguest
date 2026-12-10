Important: 2, Nit: 4, Pre-existing: 0

The core encoder is correct. `matches_every_alignment` checks every alignment and both alphabets, and I hand-checked the offset maths. The problems are in how the expanded literals pass through the rest of ripgrep's option handling, and in a test gap.

One thing I couldn't verify offline: the body links no issue. BurntSushi is usually conservative about adding new flag pairs. Neither CONTRIBUTING nor the issue templates contain a rule I can quote, so I haven't counted this as a finding. It's still the most likely reason for a quick close.

### Important

**1. Case and boundary options silently change what the base64 literals match.** The expanded literals go into the normal matcher builders. Those builders still apply the user's case and boundary settings (`crates/core/flags/hiargs.rs:485-495` for the Rust engine, `:433-442` for PCRE2). The only override the diff adds is `fixed_strings = true` (`hiargs.rs:158`).
- **Case:** base64 is case-sensitive, so case folding changes the decoded bytes. `rg -i --base64 admin` generates `YWRtaW4`, which also matches `ywrtaw4`, and that decodes to different bytes. So you get false positives. This also happens on every `--base64` run for anyone who has `--ignore-case` in their `RIPGREP_CONFIG_PATH` file.
- **Boundaries:** `-w` and `-x` restrict where a fragment of an encoded stream can match, and in an encoded blob that restriction doesn't mean anything.
- **Docs only warn:** the help text (`crates/core/flags/defs.rs:378-379`) says the combination is "usually not meaningful" and still runs it.
- **Fix:** the same match arm that forces `fixed_strings` can also force `CaseMode::Sensitive` and clear `boundary`, or it can reject the combination with an error. Either way it's a few lines in the arm the diff already adds.

**2. No test covers the one behaviour that connects the flag to the matcher.**
- **What breaks:** change `hiargs.rs:158` from `true` to `low.fixed_strings`, and all 11 new tests still pass. The defs tests only check the parsed `Base64Mode`, and the `base64.rs` tests build their own `fixed_strings(true)` matcher.
- **Why it matters:** the generated literals often contain `+`, which is a regex quantifier. Even `foo` produces some: at offset 1 the last kept char is `(0b11 << 4) | trail`, which ranges over indices 48–63 and includes 62 (`+`). With that regression, `rg --base64 foo` would compile those `+` characters as quantifiers and match the wrong things. A query whose literal starts with `+` would fail to compile at all.
- **Where the test belongs:** ripgrep tests flag behaviour end to end in `tests/feature.rs`, which has 69 `rgtest!`/`-F`-style cases. Add one `rgtest!` that searches a file containing a base64 blob with `--base64` and asserts the matched line. That catches the regression.

### Nit

- **Empty pattern:** `rg --base64 ''` matches nothing and exits 1, while `rg ''` matches every line. The cause is that `pattern_literals` returns an empty `Vec` for an empty query (`crates/core/base64.rs:71-73`), which then hits `matches_possible() == false` (`hiargs.rs:539`). `-e '' -e admin` also drops the empty pattern without saying so. Either document this or error.
- **Docs describe the wrong mechanism:** `defs.rs:364` says each pattern "is transformed into a regex", and `defs.rs:443` mentions "the rewritten regex". The code actually emits fixed-string literals. Also, `defs.rs:365` is longer than 79 columns, unlike the surrounding doc text.
- **Body claim is wrong:** "The difference between the two really only appears when searching for text with many bits set, eg. `"?"`". The edge chars are enumerated over unknown bits, so any query whose last byte ends in `11`, including `foo`, produces `+` or `/` literals. The two alphabets give different results for ordinary ASCII text.
- **Lean, duplicate enums:** `Base64Mode` (`crates/core/flags/lowargs.rs:235-259`), `Alphabet` (`base64.rs:30-45`) and the `alphabet()` mapping between them describe the same three states twice. Make `LowArgs.base64` an `Option<Alphabet>`, or have `base64.rs` take `Base64Mode` and pick the table directly, and drop `alphabet()`. Separately, `Vec::with_capacity(264)` and its three-line worst-case comment (`base64.rs:76-79`) are an unmeasured pre-size for a vector built once per pattern at startup. `Vec::new()` does the job.

Lean: -25 lines possible
