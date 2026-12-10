Important: 1, Nit: 0, Pre-existing: 0

This is a real crash fix and the code change is correct and minimal. The one problem is in the PR description, but this maintainer closes AI-written PRs when the content looks unreviewed, so it needs fixing before the PR opens.

The fix itself checks out:
- **Code:** in `bytes`, `\x` is the only one of these four sequences Python decodes. `src/black/strings.py:344` leaves `\u`, `\U` and `\N{}` alone when `is_bytes` is set and still lowercases `\x`.
- **The other caller:** the f-string path at `strings.py:410` relies on the default `is_bytes=False`. That's fine, because `fb""` isn't valid Python.
- **Placement:** the change sits in stable style. That matches where #5526 put the f-string version of the same normalization (`CHANGES.md:18`).
- **Tests:** the new cases in `tests/data/cases/format_unicode_escape_seq.py:15-16,36-37` would catch a regression. Without the guard, line 15's `\uFaCe` comes out as `\uface` and the expected output no longer matches. Line 16 also covers an uppercase `B` prefix and `\x` mixed with `\N{}` in one literal.

## Important

**1. The example in the PR body is not valid Python, so it can't produce the error the body quotes.** (`pr-body.md:8` and `:16`)

- The example is `x = b'{"name": "é"}'`. A bytes literal can't contain a raw non-ASCII character like `é`. CPython rejects it with `SyntaxError: bytes can only contain ASCII literal characters`.
- So a maintainer pasting this into `example.py` gets an AST parse failure from Black. They don't get the `INTERNAL ERROR: Black produced code that is not equivalent to the source` the body shows.
- The `--fast` output on line 16 prints the same `b'{"name": "é"}'` as the input. It shows no change at all, which contradicts "silently changes the values".
- The source almost certainly had `\u00E9`, and something decoded it into `é` while writing the body.
- On this repo, a repro that fails on paste is the signal that gets PRs closed. cobaltt7 on #5407/#5372: "we do expect you to look over what the AI did… and that submitted PRs are up to our code standards" (`policy.md:6-7`).
- **Fix:** write the input as `x = b'{"name": "\u00E9"}'` and the `--fast` output as `x = b'{"name": "\u00e9"}'`. Then run the two commands on that exact file and paste the real output.

The rest of the body checks out against the code. The claim that strings, raw strings and f-strings are unchanged holds: the `rb` early return at `strings.py:369` is untouched and `str` handling is unchanged. The checklist reasoning for putting a crash fix in stable style also holds. The 2,202-file run can't be checked offline, but it's labelled as what was run.

I'd merge this once the example is fixed.
