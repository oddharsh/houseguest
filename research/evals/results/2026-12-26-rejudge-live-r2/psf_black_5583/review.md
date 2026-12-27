Important: 1, Nit: 0, Pre-existing: 0

The code change itself is right. In `src/black/strings.py:344-346`, `\x` is still normalized in bytes literals, while `\u`, `\U` and `\N{}` are left alone there. That matches Python, where those three aren't escape sequences in bytes. The bytes check (`"b" in prefix.lower()`) is written the same way as the raw-string check next to it (`"r" in prefix.lower()`). The f-string caller at `strings.py:410` doesn't need the flag, because f-strings and t-strings can't be bytes. The new test lines in `tests/data/cases/format_unicode_escape_seq.py:15-16` / `:36-37` catch a regression: on base, `b"\uFaCe…"` and `B"\xA3\N{ox}"` change value and fail the equivalence check. They also check that an uppercase `B` prefix still gets `\x` lowercased. The CHANGES entry is under "Stable style" with the PR number, which is right for a crash fix.

### Important

**1. The reproduction in the PR body doesn't reproduce, and its output looks invented** (`pr-body.md:7-18`)
- `x = b'{"name": "é"}'` is a `SyntaxError`, because bytes literals can only contain ASCII. Black would report "cannot parse", not the equivalence error the body shows. It looks like an escape such as `\u00E9` got rendered into `é` somewhere along the way.
- Even with the escape restored, the line only reproduces the bug if the hex digits are uppercase. `b'{"name": "\u00e9"}'` is already lowercase, so the old code left it alone and it never crashed.
- The `--fast` block prints `x` unchanged, which contradicts the comment right above it ("silently changes the values"). Also, `black --fast example.py` rewrites the file and prints `reformatted example.py`; it doesn't print the source. That block isn't real terminal output.

On this repo the maintainer has closed PRs as AI-generated with "we do expect you to look over what the AI did" (cobaltt7 on #5372, #5370, #5407, quoted in `policy.md`). A repro that fails to parse on the first copy-paste is exactly what sets that off, and it sits next to the "verification above is what was run" line in the AI disclosure.

Fix: replace the example with one that really fails on `main`, such as `y = b"\N{bullet}"` alone or `x = b"\uFACE"`. Paste the real outputs, and show the `--fast` result with `cat` or `--diff`.

No lean findings. The diff is already minimal: one flag, one early return, and two test lines.

I'd merge the code once the body's reproduction is fixed.
