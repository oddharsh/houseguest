Important: 1, Nit: 3, Pre-existing: 0

This adds two new user-facing flags with no issue behind them, and the same result is already possible without changing ripgrep. That's the reason I'd hold the merge. The algorithm itself checks out: I traced the lead and trail bit enumeration at offsets 0, 1 and 2, and the trimming keeps exactly the characters the query contributes to. The `matches_every_alignment` test covers this well.

### Important

**1. A new feature with no issue behind it, and it can be done without a new flag**
- **Where:** `crates/core/flags/defs.rs:50-51` and `:341-474` (the `--base64`, `--no-base64`, `--base64url` and `--no-base64url` flags), plus the new `crates/core/base64.rs`.
- **The rule:** ripgrep's feature-request template (`.github/ISSUE_TEMPLATE/feature_request.md`) says "Suggest a new feature for ripgrep … Please describe the behavior you want and the motivation." It sends only one kind of change straight to a PR: "If you're requesting the addition or change of default file types, please open a PR. We can discuss it there if necessary." Every other feature goes to an issue first.
- **The gap:** the body links no issue and no prior discussion.
- **Why a maintainer would hold it:** the flag's whole job is to turn each pattern into a list of fixed strings and then run ripgrep's `-F` path (`hiargs.rs:149-160` swaps `patterns` and forces `fixed_strings = true`). A user can already do this with a tiny script that prints the same literals: `rg -F -f <(b64variants admin)`. Nothing new is needed from ripgrep's matching, printing or flag system.
- **The cost of merging:** four more flags and their docs, a hand-written base64 encoder (`base64.rs:138-175`) that copies `crates/printer/src/jsont.rs:231-271`, and combinations the flags can't handle (Nit 2), all for an encoding-specific search mode.
- **What would unblock it:** an issue where the maintainer agrees that `--base64` belongs in ripgrep rather than in an external generator piped through `-f`.

### Nits

1. **The docs say "regex", but the code builds fixed strings.** `defs.rs:363` says patterns are "transformed into a regex", `:371` says "The generated regex enumerates every such alignment", and `:442` says "the rewritten regex". But `hiargs.rs:149-160` builds literal fixed-string patterns. The man page should describe what actually happens.

2. **`-x`, `-w` and `-i` are accepted but give silently wrong results.**
   - With `rg --base64 -x secret`, each base64 fragment has to be the entire line, so a real embedded match is never reported.
   - With `-i`, case-insensitive matching of base64 text adds many false positives.
   - `defs.rs:376-379` only says these combinations are "usually not meaningful". Rejecting them in `HiArgs::from_low_args` would be clearer than silently producing wrong output.

3. **An empty pattern now matches nothing instead of every line.**
   - `rg ''` matches every line, but `rg --base64 ''` exits 1 with no output.
   - Cause: `pattern_literals` returns an empty vector for an empty query (`base64.rs:71-73`). The pattern list ends up empty, so `matches_possible` (`hiargs.rs:539`) returns false.
   - The base64 encoding of an empty string is itself empty, so it should match everywhere, the same as without the flag.
   - Also, `matches_every_alignment` is a unit test only. Nothing under `tests/` runs the new flags through the real CLI.

### Lean
- **`Base64Mode` duplicates `Alphabet`.** The `Base64Mode` enum and its `alphabet()` mapping (`lowargs.rs:232-258`) mirror `base64::Alphabet` one-to-one. Storing `Option<base64::Alphabet>` in `LowArgs` would drop the enum and the mapping, about 25 lines.
- **The encoder is a copy.** `encode` (`base64.rs:138-175`) repeats `jsont.rs:231-271` line for line, minus the padding. Sharing it would mean making a printer helper public, though, which is its own maintainer decision. So this one is a note, not a request.

Lean: -25 lines possible

I would not merge this as it stands. The flags need an issue where the maintainer agrees they belong in ripgrep.
