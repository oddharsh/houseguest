Important: 1, Nit: 4, Pre-existing: 0

I wouldn't merge this as it stands. The encoding logic is sound. I checked the lead and trail bit placement for offsets 0, 1 and 2, and the `264` capacity comment is right: the worst case is a query length of 2 mod 3. `matches_every_alignment` also exercises the real matcher. What holds the merge is the scope question below.

### Important

**Process / scope: two new user-facing flags with no feature issue behind them**

- **Where:** `crates/core/flags/defs.rs:47-48` (`&Base64`, `&Base64Url` added to `FLAGS`), plus `crates/core/base64.rs`, the new `Base64Mode` in `lowargs.rs` and the rewrite in `hiargs.rs:145-160`.
- **The rule:** ripgrep's only written contribution guidance is `.github/ISSUE_TEMPLATE/feature_request.md`. It asks for new behavior to be described in an issue first ("try imagining what the ideal documentation of your new feature would look like in ripgrep's man page"). The one kind of change it invites as a direct PR is file types: "If you're requesting the addition or change of default file types, please open a PR."
- **The case:** this PR adds a new search mode (`--base64`, `--no-base64`, `--base64url`, `--no-base64url`) that ripgrep would have to document and support for good. The body links no issue and no prior discussion. It also concedes that short queries (length ≤ 2) produce many false positives.
- **Why it would be held:** the maintainer turns down niche flags far more often than he takes them. Base64 secret scanning is a narrow use, and the effect can be had today with a short script that generates the expansion and runs `rg -F -f -`. Without an accepted issue, the likely reply is "please open a feature request first." The PR would be closed rather than revised.
- Holds if: no feature issue for base64 searching was opened and accepted by the maintainer before this PR.

### Nits

1. **`-i`, `-w` and `-x` are silently accepted.** `hiargs.rs:149-160` forces `fixed_strings` but leaves `case` and `boundary` alone, so `matcher_rust` at `hiargs.rs:485-495` still applies them.
   - Case: someone with `--ignore-case` in their `RIPGREP_CONFIG_PATH` runs `rg --base64 admin`. The literals are matched case-insensitively, so `YWRtaW4`-style fragments also match `ywrTAW4`. That means false positives, and they don't know why.
   - `-w` almost never matches inside a blob.
   - The docs (`defs.rs` doc_long) only say these combinations are "usually not meaningful." Forcing case-sensitive matching, or rejecting the combination, would be clearer.

2. **The docs describe the mechanism wrongly, and one doc line is too long.**
   - `defs.rs` `Base64::doc_long` says each pattern "is transformed into a regex" and that "The generated regex enumerates every such alignment." The code actually produces literal alternatives.
   - The line "using the standard alphabet defined in RFC 4648 (with \fB+\fP and \fB/\fP). This is useful for searching for" is about 110 columns. Every other doc_long in the file wraps at 79.
   - `base64.rs:51-53` claims the result "skip[s] regex parsing entirely." That isn't true under `--smart-case` or `-i`: `crates/regex/src/config.rs:106` makes `is_fixed_strings` return false, and the patterns are escaped and parsed.
   - The doc also says "literal byte string," but a pattern must be valid UTF-8 (`hiargs.rs:1019-1020`), and `-F` disables `\x` escapes. So non-UTF-8 bytes such as a raw binary key can't be searched for. That limit belongs in the doc or the PR body.

3. **The duplicate-free claim is false.**
   - `base64.rs:66-67` says the enumeration is "naturally free of duplicates," and the `literals_are_unique` test locks that in.
   - That holds within one offset but not across offsets. Offsets 1 and 2 both give 5-character literals for a 3-byte query, and they can be equal.
   - Concrete input: a `-f` file line of three NUL bytes. Offset 1 (lead 0, trail 0) and offset 2 (lead 0, trail 0) both yield `AAAAA`.
   - The duplicates are harmless, but the comment should be softened, or the literals deduplicated the way `Patterns::from_low_args` already does at `hiargs.rs:1034`.

4. **No integration test.** New flags in this repo usually come with an `rgtest!` case in `tests/feature.rs` that runs the binary end to end. This PR has only unit tests on flag parsing and on `pattern_literals`.

### Lean
- **Redundant enum:** `Base64Mode` (`lowargs.rs:232-258`) copies `base64::Alphabet` and adds a conversion `impl`. `LowArgs.base64: Option<base64::Alphabet>` would do the same job and remove the enum, the `alphabet()` impl and the conversion. Saves about 20 lines.
- **Unneeded preallocation:** `base64.rs:76-82` preallocates with `with_capacity(264)` and `with_capacity(query.len() + 3)`, each with a comment justifying it. This runs once per pattern at startup, so plain `Vec::new()` is enough. Saves about 5 lines.

Lean: -25 lines possible
