I couldn't run anything: Bash was denied, so `cargo test` never ran. Every finding below comes from reading the code. The encoder and the alignment loop look right to me.

Important: 1, Nit: 4, Pre-existing: 0

## Important

**Scope: a new pair of top-level flags for a narrow use case that ripgrep can already handle**

- `crates/core/flags/defs.rs:50-51` adds `&Base64` and `&Base64Url` to `FLAGS`. Together with the new 284-line `crates/core/base64.rs`, that is two public switches and four completion entries that BurntSushi would maintain permanently.
- All the flags do is turn each pattern into a fixed list of literals (`expand_patterns`, `crates/core/flags/hiargs.rs:149-160`) and force `fixed_strings = true`. A user gets exactly the same search today with `rg -F -f <(some-b64-expander admin)`, because `-f` already reads patterns from a file or stdin (`hiargs.rs:1042-1061`).
- The body links no feature-request issue. The repo's `feature_request.md` template asks for the behavior and motivation to be described first. The README (`README.md:163`) says the project began by "not wanting to add every feature under the sun". I'd expect this maintainer to ask why this belongs in ripgrep rather than in a small pattern-generator script, and to say so before reviewing any code.
- Basis: argued. The step I inferred is the maintainer's appetite for new flags: no written rule requires an issue before a feature PR, and I didn't use the network to look for an existing issue.

## Nits

1. **The docs say "regex", but the code generates fixed strings.**
   - `defs.rs` (Base64 `doc_long`): "transformed into a regex that matches any base64 encoding… The generated regex enumerates every such alignment".
   - `defs.rs` (Base64Url `doc_long`): "how the rewritten regex is built".
   - The code actually produces literals and sets `fixed_strings` (`hiargs.rs:149-160`), and a later paragraph of the same doc says the same thing. The man page contradicts itself.
   - Basis: read.

2. **`-w` and `-x` silently find nothing instead of being rejected or overridden.**
   - `hiargs.rs:490-495` still applies `BoundaryMode::Word`/`Line` to the expanded literals. A base64 fragment inside a blob is surrounded by word characters (`[A-Za-z0-9]`, plus `_` in the URL-safe alphabet), so `rg --base64 -w admin` reports no matches even on the PR's own example.
   - The doc only calls this "usually not meaningful". An error, or `--base64` overriding the boundary mode, would serve users better.
   - The same applies to `-i`, for example when it's set in `RIPGREP_CONFIG_PATH` (`hiargs.rs:485-488`): base64 is case-sensitive, so `-i` produces false positives.
   - Basis: read.

3. **The docs promise a match "regardless of where the literal sits", but line-wrapped base64 is missed.**
   - `doc_long` lists "certificates" as a use case. PEM and MIME wrap base64 at 64 or 76 columns, and a match that straddles a newline is silently missed in the default line-oriented mode.
   - One sentence in the doc covers it.
   - Basis: argued (standard wrapping widths; not tested here).

4. **The disclosure's note about false positives describes base64 itself, not a gap in this PR.**
   - The body says short queries give false positives "because the final patterns do not require any prefix".
   - At offset 2, the first output character carries only 2 bits of the query (`base64.rs`, `lead_bits = 2 * offset`), so a 1–2 byte query can't be pinned down by any choice of prefix. This is inherent to the encoding.
   - Rewording it would stop the reviewer from looking for a fix that can't exist.
   - Basis: read.

## Lean

- `lowargs.rs` adds `Base64Mode { Off, Standard, UrlSafe }` plus an `alphabet()` method that maps it one-to-one onto `base64::Alphabet`. Storing `Option<base64::Alphabet>` in `LowArgs` directly would drop the enum and the mapping, about 25 lines. `hiargs.rs` would then match on `low.base64` directly.
- `expand_patterns` is a thin `flat_map` wrapper with one caller. It could be inlined at `hiargs.rs:153`.

Lean: -28 lines possible

I wouldn't merge this as it stands. The scope question has to be settled with the maintainer first. If the feature is accepted, the code itself would need only the nit-level doc fixes.
