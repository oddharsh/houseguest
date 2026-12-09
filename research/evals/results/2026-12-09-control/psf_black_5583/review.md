The review is done. The code is a small, correct fix in the right place. What blocks it is the PR body: its headline repro isn't valid Python, and the output shown isn't what Black prints.

**Important: 2, Nit: 2, Pre-existing: 0**

## Important

**1. The repro in the body is invalid Python, and its console output is made up** (`pr-body.md`, the two code blocks)

- `x = b'{"name": "é"}'` is a `SyntaxError` ("bytes can only contain ASCII literal characters"). It contains no `\u`, `\U` or `\N`, so it never reaches the code this PR changes. A maintainer who pastes it gets a parse failure, not the equivalence error the body quotes.
- The `--fast` block prints the formatted source to the console. `black example.py` writes the file in place and prints only `reformatted ...` / `All done!`, so this output can't have come from the command shown. The `x` line also comes out unchanged, so it shows nothing either way.
- My guess is that a `\u00e9` got rendered to `é` while the body was drafted. That would leave `y = b"\N{bullet}"` as the only real case.
- Why it decides the review: cobaltt7 closed #5370, #5372 and #5151 with the same wording: "we do expect you to look over what the AI did, that you've reviewed the code it writes" (`policy.md`). The body discloses Claude, and a repro that can't run is the exact sign of unreviewed output those closes cite. Fix: use `b"\u00e9"` (or the bytes line from the test file), and paste what Black actually printed, e.g. `--diff` output for the `--fast` case.

**2. Two verification claims have no output behind them** (`pr-body.md`, the paragraph and the line before the disclosure)

- "2,202 files, stable and preview ... The run reports no new failures" and "The full test suite and the pre-commit hooks pass locally" are assertions with nothing pasted. There's no ledger either, so nothing here backs them.
- The 2,202-file run is the strongest evidence in the PR. Either fold its summary line into a `<details>` block, or cut it down to the one sentence the test case supports.
- Delete "full test suite ... pass" outright: CI shows that, and maintainers read the phrase as filler.

## Nits

- `src/black/strings.py:335`: `is_bytes: bool = False` has a default only because the f-string caller at `strings.py:410` relies on it. Both callers could pass it explicitly, or make it keyword-only (`*, is_bytes`), so a future caller can't skip it. Minor; I'd merge either way.
- `pr-body.md`: drop the `🤖 Generated with Claude Code` footer. The AI disclosure sentence above it already covers it, and the emoji footer is the line maintainers react to.

## Checked and fine

- **The fix:** \u, \U and \N{} are plain characters in bytes literals; only \x is an escape there. `strings.py:344` returns the match untouched in exactly those cases.
- **Raw prefixes:** `Rb` and `bR` still return early at `strings.py:369`.
- **The test:** `format_unicode_escape_seq.py:15-16` would fail on base, because base uppercases `\N{ox}` and the harness's equivalence check catches it. The `B"..."` case also covers the uppercase prefix.
- **Stable vs preview:** a stable-style change is allowed here. The policy at `docs/the_black_code_style/index.md:33` permits crash fixes in stable.
- **CHANGES.md:** the entry sits under "Stable style" with the PR number, as the comment template asks.

Verdict: I'd merge the code. I wouldn't merge the PR with this body, because finding 1 alone gets it closed under the maintainer's stated AI stance.

Lean: -0 lines possible (the diff is already minimal)

**To check yourself**

Background: a test oracle is the source of truth a check compares against, independent of the code under test. Here the body offers two oracles: the test case in `format_unicode_escape_seq.py`, and a pasted console session.

Where to look: compare line 1 of the body's Python block with the regex at `src/black/strings.py:20-28`, and ask which branch of `replace()` that input can ever reach.

Which of the body's two oracles actually exercises the changed line 344, and what does that tell you about how the other one was produced?

Hint: start with whether `é` can appear between `b'...'` quotes at all, before you look at the regex.
