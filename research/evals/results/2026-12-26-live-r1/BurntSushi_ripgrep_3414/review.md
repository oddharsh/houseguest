I reviewed this PR as BurntSushi would, and I wouldn't merge it as it stands. There is one blocking concern, about whether the feature belongs in ripgrep at all; the code itself looks correct. Bash was denied after my first call, so I ran no builds or tests. Everything below comes from reading the code.

Important: 1, Nit: 3, Pre-existing: 0

### Important

**Scope / process: two new flags with no prior feature request**

1. `crates/core/flags/defs.rs:50-51` registers `&Base64` and `&Base64Url`, and `defs.rs:341-475` defines them. That adds two flags, two negations, a new `Base64Mode` in `crates/core/flags/lowargs.rs:235` and a 284-line module `crates/core/base64.rs`. The body links no issue and no discussion.
   - The repo sends new features through an issue first. `.github/ISSUE_TEMPLATE/feature_request.md:12-20` asks requesters to "describe the behavior you want and the motivation", and to imagine "what the ideal documentation of your new feature would look like in ripgrep's man page". The one exception it gives is "If you're requesting the addition or change of default file types, please open a PR."
   - ripgrep's flag surface is large, and the maintainer owns every flag permanently. A niche, secret-scanning flag pair that arrives as a finished PR is the likeliest reason this gets closed, with a request to open an issue first. The body itself admits a gap ("short search strings (length≤2) will have many false positives"), which is the kind of design question an issue would settle before code.
   - Basis: argued. The template is read; that this maintainer closes unrequested flag PRs is inferred, not quoted.
   - Holds if: no issue or discussion about base64 search exists that this PR answers.

### Nits

1. **The docs describe a regex, but the code builds plain literals.**
   - `crates/core/flags/defs.rs:364` says each pattern "is transformed into a regex", and `defs.rs:443` mentions "the rewritten regex". But `crates/core/flags/hiargs.rs:149-159` passes literal strings with `fixed_strings = true`, and `base64.rs:44-46` says the same.
   - `defs.rs:365` is about 110 columns wide. The surrounding `doc_long` text wraps at 79.
   - Basis: read.

2. **A known limit is missing from both the docs and the body: base64 that wraps across lines never matches.**
   - Each literal is a single run of characters on one line. PEM and MIME base64 wrap every 64 or 76 characters, so a query whose encoding crosses a line break is silently missed.
   - The body's own example (`coredns/plugin/test/file.go`, a certificate blob) is exactly that kind of data.
   - One sentence in `doc_long` would cover it.
   - Basis: argued. This follows from `-F` literals plus line-oriented search; I didn't run it.

3. **`-i`, `-w` and `-x` combine silently, including when they come from a config file.**
   - `hiargs.rs:485-495` still applies `self.case` and `self.boundary` to the expanded literals.
   - A user with `--ignore-case` in `RIPGREP_CONFIG_PATH` who runs `rg --base64 admin` gets case-folded base64 literals and a lot of false positives.
   - `-w` drops almost every real hit, because the literal sits in the middle of a word-character blob.
   - `defs.rs:377-379` only says the combination is "usually not meaningful". Overriding these flags or rejecting the combination would be safer than a doc line.
   - Basis: read.

### Lean

The PR could be about 35 lines shorter:

- **Two enums that map 1:1.** `lowargs.rs:235-258` (`Base64Mode` plus `alphabet()`) only translates to `base64::Alphabet` (`base64.rs:23-39`). Storing `Option<base64::Alphabet>` in `LowArgs` removes the extra enum and its mapping. About 20 lines.
- **Unneeded encoder branches.** `base64.rs:132-170` copies `crates/printer/src/jsont.rs:231-274` (which can't be reused: it's in another crate and pads with `=`). `pattern_literals` already controls the buffer, so it could zero-pad `padded` to a multiple of 3 and slice the characters it needs. The two `remainder()` arms (`base64.rs:148-167`) would then go away. About 15 lines.

Lean: -35 lines possible
