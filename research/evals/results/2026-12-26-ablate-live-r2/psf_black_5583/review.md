I've read the diff, the escape regex and its callers, the docs and the policy, and the code fix holds up. I found one problem, in the PR body.

Important: 1, Nit: 0, Pre-existing: 0

## Important

### The PR body's reproduction doesn't reproduce

**pr-body.md:8 and :16.** The first example is `x = b'{"name": "é"}'`, with a literal `é` inside a bytes literal. Python rejects that as a SyntaxError ("bytes can only contain ASCII literal characters"). So Black would report "cannot parse", not the equivalence error the body shows. The body's own `--fast` output at line 16 prints that line exactly as it went in, which contradicts the claim right above it that `--fast` "silently changes the values." The example was probably meant to be `b'{"name": "\u00E9"}'`, and the escape got turned into `é` somewhere along the way.

This matters for this repo in particular. The maintainer has closed AI-assisted PRs where the author hadn't checked the output: "we do expect you to look over what the AI did" (cobaltt7 on #5407, #5372 and #5370, quoted in policy.md). A headline repro that fails to parse is the first thing they'd notice.

**Fix:** use `x = b'{"name": "\u00E9"}'` as the input and `x = b'{"name": "\u00e9"}'` in the `--fast` output. Then run both commands again and paste what they actually print.

Basis: read. pr-body.md:8 and :16 show the literal `é` (from Grep). The rule that bytes literals must be ASCII is Python's own; I didn't run it here.

## What I checked and found nothing in

- **Correctness of the fix.** `UNICODE_ESCAPE_RE` (src/black/strings.py:20-28) matches `\u`, `\U`, `\x` and `\N{}`. The new guard at strings.py:344 only lets `\x` through for bytes, and `\x` is the only one of the four that is an escape in bytes. Raw prefixes were already skipped before this change (strings.py:369). The check `"b" in prefix.lower()` covers `b`, `B`, `br` and `Rb`.
- **Other callers.** `linegen.py:570` (`visit_STRING`) is the only caller of `normalize_unicode_escape_sequences`, and it now passes the prefix through. The f-string path (strings.py:410) calls the helper without `is_bytes`, which is correct because f-strings and t-strings can't be bytes.
- **Stability policy.** The normalization is in the stable style with no preview gate at linegen.py:570. Before this change, any bytes literal containing `\u`, `\U` or `\N` either crashed Black or changed the value, so no output that was correct before changes. That makes it a crash fix under the stable style, and the CHANGES.md entry is in the right section.
- **Docs.** current_style.md:254-257 describes the normalization for strings only, so it doesn't need changing.
- **Tests.** The test case covers mixed-case `\u`, `\U` and `\N` in bytes, and a `B` prefix where `\x` is still lowercased.
- **Lean.** Nothing to trim. The `is_bytes` default keeps the f-string caller unchanged.

Once the body's example is fixed, I would merge.
