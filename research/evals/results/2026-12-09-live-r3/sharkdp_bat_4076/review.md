Important: 1, Nit: 2, Pre-existing: 1

The fix itself is correct. I checked the guard at `src/input.rs:298` against the byte layout. With the BOM, each UTF-16BE code unit starts at an even offset. So "even length and ends with `00 0A`" holds only when the last code unit is U+000A:
- U+4E0A (`4E 0A`) fails `ends_with` and keeps reading.
- U+0Axx stops `read_until` at an odd length and keeps reading.

The test fixture matches the base `utf16` test, which expects `"hello world\nthis is a test\n"` from `test_UTF-16BE.txt`. So the new numbered-output assertion would fail on base and catch a regression. I'd merge once the changelog placeholder is fixed.

## Important

**1. The changelog entry has a placeholder instead of the PR number: `CHANGELOG.md:29`**
`CONTRIBUTING.md` ("Changelog entry format") says: *"Please replace `#123` with the number of your pull request (not issue) and `@user` by your GitHub username."* The entry reads `see #XXXX (@cindykrafft)`. Put in the real PR number once the PR is open. Otherwise it gets merged as literal `#XXXX`, or a maintainer has to fix it by hand.

## Nit

**1. The parity half of the guard has no test: `src/input.rs:298`**
Delete `first_line.len() % 2 == 0 &&` and every test still passes. The new test's fixture ends line 1 cleanly, and `test_UTF-16BE-complicated.txt` ends its first read on `4E 0A`, so neither checks parity. The input that needs parity is a code unit ending in `00` followed by one starting with `0A`, e.g. BOM + `01 00 0A 41 00 0A` (U+0100, U+0A41, newline). Without the parity check, the first line would be cut between those two code units. One more case in the existing `utf16le`-style unit tests in `src/input.rs` (around line 508) would cover it.

**2. A comment sits inside the `else if` condition: `src/input.rs:294-299`**
The comment is wedged between `== Some(ContentType::UTF_16BE)` and `&& !(...)`, and the negated compound condition reads slower than a named value. Something like `let be_line_complete = first_line.len() % 2 == 0 && first_line.ends_with(&[0x00, 0x0A]);` with the comment above it, then `else if content_type == Some(UTF_16BE) && !be_line_complete`, reads more plainly and costs one line.

## Pre-existing

**1. `read_utf16_line` checks for the end of a line without checking parity: `src/input.rs:382-384`**
It treats any `buf` ending in `preceded_by_char, read_until_char` as a line end, whatever the alignment. So in BE, the same `01 00 | 0A 41` boundary on any later line would split a line early. That code dates from before the base, and the diff doesn't make it reach any new input. It belongs in a separate PR, not this one.
