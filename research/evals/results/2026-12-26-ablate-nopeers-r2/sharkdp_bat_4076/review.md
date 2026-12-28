I've finished reading the code and found nothing that blocks the merge. Here's the review.

Important: 0, Nit: 1, Pre-existing: 1
No blocking issues

**What I checked**

- **The bug is real.** `src/input.rs:279` reads the first line with `read_until(b'\n')`. That line starts with the BOM `FE FF` and, in a plain UTF-16BE file, ends on `00 0A`. Before this change, `src/input.rs:300` then always called `read_utf16_line(.., 0x0A, 0x00)`. The loop in that function (`src/input.rs:374-390`) reads on to the *next* `0x0A` before it checks for a `00 0A` ending, so line 2 was always added to line 1.
- **The fix is correct.** The BOM is part of `first_line`, so an even length means the buffer ends on a whole UTF-16 code unit. An even length ending `00 0A` can only be U+000A.
- **The even-length check is needed.** For example, `FE FF 4E 00 0A` (U+4E00 followed by a code unit whose high byte is `0A`) has length 5 and ends `00 0A`. Without the check, the first line would be cut in the middle of a character. So the check isn't redundant, and there's nothing to trim.
- **UTF-16LE is unchanged.**
- **The new test catches the bug.** On the base code, `utf16be_first_line_not_merged_with_second` (`tests/integration_tests.rs:2105`) would print `   1 hello world\nthis is a test\n`. The existing `utf16` test can't show the difference because it uses `--plain` (`tests/integration_tests.rs:2063-2077`). This matches the PR body. I didn't run the tests; this comes from reading the code and the existing test output.
- **The body's claims hold**, and it states that an AI agent wrote the change. No written AI policy forbids this.

**Nit**

- `CHANGELOG.md:29`: the entry says `see #XXXX`. `CONTRIBUTING.md:43` says: "Please replace `#123` with the number of your pull request (not issue)". Fill it in once the PR number exists. Basis: read

**Pre-existing**

- `src/input.rs:317-322` and `src/input.rs:374-390`: after the first line, `read_line` passes each later UTF-16 line to `read_utf16_line`, which only checks the last two bytes and ignores where character boundaries fall. In UTF-16BE, a line containing U+4E00 followed by U+0A41 (bytes `4E 00 0A 41`) is cut after `4E 00 0A`, and every line after it is decoded from the wrong byte. UTF-16LE has the same problem the other way round: `41 0A 00 4E` (U+0A41 followed by U+4E00) is cut after `0A 00`. The diff doesn't touch these lines and doesn't make this worse. Basis: read

Would merge once the changelog number is filled in.
