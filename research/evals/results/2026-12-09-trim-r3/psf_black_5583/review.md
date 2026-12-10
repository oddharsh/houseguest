Important: 1, Nit: 0, Pre-existing: 0

The code change is correct and minimal. My one hold is the body's reproduction, which doesn't run as written. I would merge once that example is fixed.

### Important

**Broken repro in the body**

- **`pr-body.md:8`**: The first example, `x = b'{"name": "é"}'`, is not valid Python. Bytes literals may contain only ASCII characters, so a maintainer who pastes it gets `SyntaxError: bytes can only contain ASCII literal characters` from Python, and `black` fails with "cannot parse". They don't get the "not equivalent to the source" error the body claims.
- **`pr-body.md:16`**: The `--fast` output repeats `x = b'{"name": "é"}'` unchanged, which doesn't show a value changing. The source was probably `b'{"name": "\u00E9"}'` (which `--fast` turns into `\u00e9`), and the escape got decoded when the body was written.
- **Why it blocks**: This is the PR's main evidence. The policy sweep shows cobaltt7 closing AI-generated PRs (#5372, #5370, #5151) when the submitter hadn't checked the output. This PR discloses AI use, so a repro that fails with a different error is the first thing a maintainer would push back on.
- **Fix**: Change the source to an escape that is really there, such as `b'{"name": "\u00E9"}'`, and show the actual `--fast` output `b'{"name": "\u00e9"}'`.

### What I checked and found sound

- **Stable style**: `visit_STRING` calls `normalize_unicode_escape_sequences` with no preview gate (`src/black/linegen.py:570`). So a stable-style fix with a CHANGES.md entry under "Stable style" is the right place. Any input whose output changes either crashed before or had its value silently changed under `--fast`.
- **Raw bytes**: The `"r" in prefix.lower()` early return (`strings.py:369`) runs before the new `is_bytes` check, so `rb`/`Rb` literals still skip normalization entirely.
- **`\x` in bytes**: It is still lowercased, which keeps the same value. The test covers it: `B"\xA3\N{ox}"` becomes `b"\xa3\N{ox}"`.
- **f-string caller** (`strings.py:410`): It relies on the `is_bytes=False` default. That's correct because f-/t-strings can't have a `b` prefix, so the default isn't extra code.
- **Tests**: The new cases are in the existing `format_unicode_escape_seq.py` data file and cover `\u`, `\U` and `\N{}` in bytes, plus an upper-case `B` prefix.
