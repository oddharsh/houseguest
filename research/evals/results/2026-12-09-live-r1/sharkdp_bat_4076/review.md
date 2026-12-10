Next I'm writing up the findings. I've read the diff, the body, CONTRIBUTING and the relevant parts of `src/input.rs` and the tests.

Important: 0, Nit: 3, Pre-existing: 1
No blocking issues

I checked the fix by hand. With the UTF-16BE BOM (`FE FF`), each character starts at an even byte offset. So a first read that stops at an even length after `00 0A` really did stop at a newline. The two ways the old forced extra read was needed are both still handled:
- `0x0A` is the low byte of another character, e.g. U+4E0A gives `4E 0A`. The line doesn't end in `00 0A`, so it keeps reading.
- `0x0A` is the high byte of a character, e.g. U+0A05 gives `0A 05`. The first read then stops at an odd length, so it keeps reading.

If the file has no trailing newline, `read_utf16_line` gets `n == 0` and returns, so EOF is fine. The new test would fail against the base code: the merged line prints as `   1 hello world\nthis is a test\n`, so the regression is caught. I'd merge it after the changelog fix.

### Nits

1. **Changelog placeholder.** `CHANGELOG.md:9` has `see #XXXX`. CONTRIBUTING.md (section "Changelog entry format") says: "Please replace `#123` with the number of your pull request (not issue)". Put in the real number once the PR is opened.

2. **The condition is hard to read.** `src/input.rs:294-299` folds the new check into the `else if` as `A && !(B && C)` and puts a comment in the middle of the condition. A named bool before the `if` reads better and is the same number of lines:
   ```rust
   // In UTF-16BE '\n' is 00 0A; read_until(b'\n') may already have read the whole first line.
   let first_line_complete = first_line.len() % 2 == 0 && first_line.ends_with(&[0x00, 0x0A]);
   ...
   } else if content_type == Some(ContentType::UTF_16BE) && !first_line_complete {
   ```

3. **The test checks the reader from too far away.** This bug is about where `InputReader::try_new` splits the first line. The codebase already tests that split directly with byte-level unit tests in `src/input.rs`: `utf16le` at :508 and `utf16le_issue3367` at :620, which assert `reader.first_line`. There's no UTF-16BE version. A unit test that asserts `first_line == b"\xFE\xFF\x00a\x00\x0A"` for input `\xFE\xFF\x00a\x00\x0A\x00b` would follow that pattern and point straight at the bug. The integration test can stay, but it's the weaker of the two.

### Pre-existing

- **`read_utf16_line` (`src/input.rs:368-392`) doesn't check byte parity.** It only looks at the last two bytes of `buf`, so later lines split in the wrong place when a newline-like byte pair spans two characters:
  - UTF-16BE: U+0100 followed by U+0A05 is `01 00 0A 05`. The read stops after `01 00 0A` and the line breaks in the middle of a character.
  - UTF-16LE has the same problem with any U+0Axx followed by U+yy00.

  This PR's first-line check is parity-aware, but `read_line` (`src/input.rs:317-322`) still has the bug for every line after the first. It belongs in a separate PR.

Lean: nothing to cut. The fix is a one-condition change and the test is 13 lines.
