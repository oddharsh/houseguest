Important: 1, Nit: 0, Pre-existing: 0

**The fix:** I'd merge the code. The only blocker is the example in the PR body.

The code change is correct. In bytes literals, `\u`, `\U` and `\N{...}` aren't escape sequences, so changing their case changes the bytes value. Black then either fails its safety check or, with `--fast`, silently changes the program. The new guard at `src/black/strings.py:344` (`if is_bytes and not groups["x"]: return m.group(0)`) leaves those alone and still lowercases `\x`, which is a real escape in bytes and keeps its value. The bytes check reads the prefix case-insensitively (`"b" in prefix.lower()`), the same way the raw-string check two lines above does, and the `B"..."` test covers an uppercase prefix. The f-string caller at `strings.py:410` uses the default `is_bytes=False`, which is right because f-strings can't be bytes. The new tests sit in the stable case file `tests/data/cases/format_unicode_escape_seq.py` with no flags. That fits CONTRIBUTING's stability policy, since this fixes a crash and anything that formatted before formats the same. The CHANGES.md entry is in the right section ("Stable style") and cites the PR number.

### Important

**The PR body's reproduction is not valid Python, and its sample output contradicts its own claim** (`pr-body.md:8` and `pr-body.md:16`)
- **The example is a syntax error.** Line 8 is `x = b'{"name": "é"}'`. Bytes literals can only hold ASCII characters, so Python rejects this as `SyntaxError: bytes can only contain ASCII literal characters`. Black's safety check would fail to parse the source; it wouldn't report "not equivalent to the source". So the snippet doesn't show the bug it describes. It looks like a `\u00E9` (or similar) got decoded into a literal `é` somewhere while the body was drafted.
- **The `--fast` output undercuts the claim.** It's introduced with "silently changes the values", but line 16 prints `x = b'{"name": "é"}'`, identical to the input. Only the `\N{bullet}` line actually shows a change.
- **Why it holds the merge.** The body says the PR was written with Claude Code. This maintainer has been closing AI-generated PRs whose authors evidently didn't review the output (cobaltt7 on #5372, #5370, #5151, #5407: "we do expect you to look over what the AI did… and that submitted PRs are up to our code standards"). A motivating example that can't be Python and output that contradicts the sentence above it is exactly what triggers that response.
- **Fix:** use a reproduction that is actually valid and re-run it, e.g. `x = b'{"name": "\u00E9"}'`. Its `--fast` output should show `\u00e9`.

No blocking issues in the code itself; I'd merge once the body example is fixed and re-checked.
