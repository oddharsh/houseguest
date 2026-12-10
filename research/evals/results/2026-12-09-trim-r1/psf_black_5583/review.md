Important: 1, Nit: 0, Pre-existing: 0

The code change is correct and I would merge it once the PR description is fixed.

The fix is in `src/black/strings.py:344-346` and the caller at `:372-374`. In bytes literals, `\u`, `\U` and `\N{}` are plain characters, so they are now left alone. `\x` is a real escape in bytes, so it is still lowercased. Raw strings were already skipped. The f-string caller at `strings.py:410` relies on the new `is_bytes=False` default, which is fine because bytes literals can't be f-strings. Escape normalization runs in stable style (`linegen.py:570`, no preview gate), so a stable changelog entry is the right place. The new test cases at `tests/data/cases/format_unicode_escape_seq.py:15-16` cover each of `\u`, `\U` and `\N{}`, plus mixing them with `\x` and an uppercase `B` prefix.

### Important

**The reproduction in the PR body is wrong** (`pr-body.md:8` and `:16`)

- **Line 8:** `x = b'{"name": "é"}'` is not valid Python. A bytes literal can only contain ASCII characters, so a maintainer who pastes this gets `SyntaxError: bytes can only contain ASCII literal characters`, and Black reports "cannot parse", not the "not equivalent to the source" error the body shows. The original was almost certainly `b'{"name": "\u00E9"}'`, and the escape got turned into `é` somewhere while the body was being written.
- **Line 16:** the `--fast` output says it "silently changes the values", but shows `x` unchanged: the same string as line 8.

So, as written, the example fails to show the bug for one of its two lines. The PR also says it was written with Claude Code. The maintainer (cobaltt7) has repeatedly closed or pushed back on AI-written PRs where the author clearly hadn't checked what the AI produced (#5407, #5372, #5370, #5151). A repro that doesn't run is the kind of thing that triggers that response. The fix: change line 8 to use a real escape, for example `b'{"name": "\u00E9"}'`, and line 16 to the actual `--fast` output, for example `b'{"name": "\u00e9"}'`.

The rest of the body checks out against the code: the changelog entry, the stable-style reasoning, and the claim that strings, raw strings and f-strings are unaffected.
