The fix is correct and I'd merge it. The only change I'd ask for is filling in the PR number in the changelog.

Important: 0, Nit: 1, Pre-existing: 1
No blocking issues

**What I checked**
- **The bug and the fix:** the bug is real. With `test_UTF-16BE.txt`, the first `read_until(b'\n')` at `src/input.rs:279` already stops right after the first line's `00 0A`. The BE branch then calls `read_utf16_line`, which reads on to the next `0x0A`, so line 2 gets pulled into line 1. The new guard at `src/input.rs:298` skips that second read only when the line so far has an even length and ends in `00 0A`. The 2-byte BOM keeps the byte offsets aligned, so that pair can only be a real U+000A.
- **The tricky fixture still works:** with `test_UTF-16BE-complicated.txt` (上 = `4E 0A`), the first read ends on `4E 0A`. That isn't `00 0A`, so the extra read still happens, and the existing `utf16be` test still covers that path.
- **The new test catches the bug:** on base, the output would be `   1 hello world\nthis is a test\n`, so the assertion at `tests/integration_tests.rs:2114` fails. It asserts only line numbering and text, which is the documented behaviour.
- **The body's claims hold up:** the existing `utf16` test uses `--plain`, which hides the merged line, and UTF-16LE is unaffected, because its branch's `read_until(0x00)` only consumes the trailing `00`. I couldn't verify the #3763 reference offline, but it doesn't affect the change.
- **Policy:** I found no written AI policy (`policy.md`), and the body has a disclosure paragraph.

**Nit**
1. **Changelog placeholder (`CHANGELOG.md:29`):** the entry says `see #XXXX`. `CONTRIBUTING.md` says: "Please replace `#123` with the number of your pull request (not issue)". Put in the real number once the PR is opened.

**Pre-existing**
1. **`read_utf16_line` doesn't check alignment (`src/input.rs:382-388`):** it treats any `00 0A` (BE) or `0A 00` (LE) at the end of the buffer as a line ending, wherever it falls. For example, the BE text "一ਗ" (U+4E00 U+0A17) is the bytes `4E 00 0A 17`. `read_until(0x0A)` stops after `4E 00 0A`, the check sees `00 0A`, and the line is split in the middle of a character. This happens in `read_line` (`:318`, `:321`) for every line, and in the first-line fallback that this PR still calls when its alignment check fails. The PR doesn't make it worse; it's a separate fix, best done by checking `buf.len() % 2 == 0` inside `read_utf16_line`.
