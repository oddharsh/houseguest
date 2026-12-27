Important: 0, Nit: 1, Pre-existing: 1
No blocking issues

I traced the fix through `src/input.rs`. Before the change, the BE branch in `try_new` always called `read_utf16_line`. That function always does a fresh `read_until(0x0A)` before it checks whether the line has ended. So when the first `read_until(b'\n')` had already stopped at a real `00 0A`, the first line also took in line 2.

The new guard is correct:
- **Byte offsets:** `content_inspector` only reports UTF-16 when there's a BOM. That keeps the BOM's two bytes inside `first_line`, so even length means the `00 0A` sits on a character boundary and must be U+000A.
- **Odd-length case:** a `0A` inside a character such as U+4E0A leaves the length odd, so that case still takes the extra read. The existing `utf16be` test, which uses the `-complicated` fixture, still covers it.
- **Short input:** a file with no newline goes to EOF on the first read, so it's unaffected.

The new test checks numbered output of `test_UTF-16BE.txt`. That would fail on the base code, as the body says: line 1 would contain both lines and only one line number would print. The `utf16` test passes on the base only because it uses `--plain`, which matches the body's explanation.

The body's claims match the code. It also discloses the AI use, which is all the maintainers' comments on AI ask for: #3576 shows a collaborator engaging with Copilot's suggestions, not pushing back on them.

## Nits

- **`CHANGELOG.md:29`: entry says `see #XXXX`.** `CONTRIBUTING.md:43` says: "Please replace `#123` with the number of your pull request (not issue)". Fill in the PR number once it exists. The changelog CI check will likely flag the placeholder otherwise.

## Pre-existing

- **`src/input.rs:382-387`: `read_utf16_line` decides a line has ended without checking that the pair is aligned to a character.** It ends a line when the last two bytes of `buf` are `preceded_by_char, read_until_char`, but never checks that `buf.len()` is even. In BE, U+xx00 followed by U+0Axx (Gurmukhi) gives `xx 00 0A yy`. That splits the line in the middle of a character, and every later line is then misaligned. LE has the same problem with a U+0Axx character followed by U+xx00, for example `一` (U+4E00). The diff's new guard does make the parity check, but only for the first line, so applying `buf.len() % 2 == 0` inside `read_utf16_line` would cover every line. This is rare and wasn't introduced by this PR.

I would merge once the changelog number is filled in.
