Important: 1, Nit: 0, Pre-existing: 0

The code change is correct and tested. The one thing I'd hold the merge on is the PR description.

**Important**

*The description's reproduction doesn't reproduce*

- **`pr-body.md:8` and `:16`:** the first example is `x = b'{"name": "é"}'`, with a literal `é` inside a bytes literal. That isn't valid Python: bytes literals can only hold ASCII characters, so it fails with `SyntaxError: bytes can only contain ASCII literal characters`.
  - Run on that file, Black would report "Cannot parse", not the `INTERNAL ERROR: ... not equivalent to the source` shown in the console block.
  - The `--fast` output on line 16 is identical to the input, so it doesn't show the value change it claims ("silently changes the values").
  - It looks like an original `\u00E9` / `\u00e9` got decoded to `é` somewhere while the description was being drafted.
  - This matters more than a typo here. The maintainer has closed AI-assisted PRs over signs that nobody checked the output (#5407, #5372, #5370, #5151: "we do expect you to look over what the AI did"). This PR declares AI use, and its lead example doesn't run.
  - Fix: replace it with something like `x = b'{"name": "\u00E9"}'`, with the `--fast` output showing `\u00e9`. The second example, `y = b"\N{bullet}"` → `b"\N{BULLET}"`, is valid and can stay.

**What I checked and found sound**

- **The fix itself (`src/black/strings.py:344` and `:372-374`):**
  - `\u`, `\U` and `\N{}` are left alone when the prefix contains `b`, which covers `B` and `Rb`. Raw prefixes already return early at `:369`.
  - `\x` is still lowercased in bytes, which keeps the bytes value the same.
  - The check runs after the even-backslash test, so escaped backslashes behave as before.
- **The other caller:** `normalize_fstring_unicode_escape_sequences` (`:410`) leaves `is_bytes` at its default. That's correct, because f-strings and t-strings can't be bytes.
- **Stable vs. preview:** the call at `linegen.py:570` isn't preview-gated, so this is a stable-style crash fix. It only changes bytes literals that crashed before, which the stability policy allows. The changelog entry is in the stable section.
- **Tests:** the new cases in `tests/data/cases/format_unicode_escape_seq.py:15-16` / `:36-37` cover mixed `\u`, `\U` and `\N`, an uppercase `B` prefix, and `\x` still lowercased next to `\N`. The file has no preview flag, so the cases run under the stable style.

Once the example in the description is fixed, I'd merge this.
