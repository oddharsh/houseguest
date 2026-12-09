Important: 1, Nit: 5, Pre-existing: 0

**Important**

**Process: a new feature with no prior discussion**

- Where: the whole PR. It adds 2 user-facing flags (`--base64`, `--base64url`), a 284-line module (`crates/core/base64.rs`), a new `LowArgs` field, and hand-written zsh completion.
- What's missing: no issue is linked, and the body points to no discussion where anyone agreed ripgrep should do this.
- The rule: `.github/ISSUE_TEMPLATE/feature_request.md` asks for features to be proposed as issues, with the ideal man-page docs. Only file-type changes are told to go straight to a PR.
- Why it blocks: BurntSushi is strict about flag count, and each new flag is a permanent maintenance cost. This is the likeliest reason the PR gets closed unreviewed, however good the code is.
- What I'd ask for: open the issue, show a real use case (e.g. grepping logs or k8s secrets for a base64-embedded token), and say why `rg "$(echo -n admin | base64)"` and its 3 offset variants don't cover it. Then come back with the PR.

**Nits**

1. **The docs say "regex" but the code takes the fixed-strings path.** `crates/core/flags/defs.rs` (diff line 363) says the pattern is "transformed into a regex", while diff line 375 says the flag implies `--fixed-strings`, and `hiargs.rs` does force `fixed_strings = true`. A user who reads the first sentence will expect regex syntax in the query to work. It doesn't.

2. **`rg --base64 ''` matches nothing; `rg ''` matches every line.**
   - Why: `pattern_literals` returns an empty vec for empty input (diff line 71), and a test pins that behavior (diff lines 204-205). With no patterns left, `matches_possible` in `hiargs.rs` returns false, so rg exits 1 without searching.
   - Both readings are defensible, since the encoding of "" is "". But the flag silently departs from what an empty pattern means everywhere else in rg. It should either match the plain-rg behavior or be documented.

3. **`-i`, `-w` and `-x` are accepted and then misbehave.**
   - The docs say combining them is "usually not meaningful."
   - `-i` widens the search to case-folded base64, which is mostly false positives.
   - `-w` and `-x` rarely match, because base64 runs inside longer base64 blobs have no word or line boundaries.
   - ripgrep already rejects flag combinations that can't make sense. Rejecting these in `hiargs.rs` beats a doc caveat users won't read.

4. **Em dashes in the `Alphabet` doc comments** (diff lines 32 and 34). Every other doc comment in `crates/core` uses commas or colons.

5. **The CHANGELOG has no entry.** The `TBD` section at the top of `CHANGELOG.md` is where a `FEATURE #NNNN` line would go. This depends on the issue number from the Important finding, so it's low priority until that exists.

**Pre-existing**

None.

**Ledger and body claims**

There's no ledger, so I checked the body's claims against the code:

- **No padding:** true. That's a real reason the printer's `base64_standard` in `crates/printer/src/jsont.rs:231` can't be reused as is, and it's private to another crate anyway.
- **False positives for queries of 2 bytes or fewer:** true, and acknowledged in the body.
- **The 3-alignment expansion:** I traced the lead- and trail-bit enumeration at offsets 0, 1 and 2, and it's correct.

**Lean**

I found nothing in the contributor's lines I'd cut. The hand-written encoder is the cheapest option short of adding a dependency or exposing a private printer function.

I wouldn't merge this as it stands. The code is careful, but the feature needs an accepted issue first.

---

**Teaching note (lens 7, narrative review).** Jane Street's Crepezzi says to "still have the discussion about whether or not the thing is warranted" when a feature arrives fully formed, and that's the blocker here. Everything technical in this PR is fixable in a round; the missing issue isn't, because only the maintainer can say yes to 2 more flags.

The same thing happened to `--json` in ripgrep. It went through a long issue thread before any code landed, because once a flag ships it's very hard to take back.

**To check yourself**

*Background:* rg's empty-pattern rule is that `''` matches every line, because the empty string occurs at position 0 of any line. `--base64` changes what the user's text means: it now stands for "the encoded bytes of this text," not the text itself.

*Where to look:* the expansion in `hiargs.rs` lines 145-160 and the early return at line 539.

Should `rg --base64 ''` match every line or no lines? Defend your answer by saying what the base64 encoding of zero bytes is.

Hint: encode `""` by hand, then ask whether that string appears in every line.
