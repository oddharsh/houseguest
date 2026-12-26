Important: 0, Nit: 2, Pre-existing: 1
No blocking issues

The fix is correct. Files whose UTF-16BE encoding is detected start with a BOM (`FE FF`), so every character begins at an even offset. When `first_line` has even length and ends in `00 0A`, the last two bytes can only be U+000A. When the `0A` byte belongs to another character, the line doesn't match and the old path still runs:
- **U+4E0A:** ends in `4E 0A`.
- **U+0A00:** ends at odd length.

This is the reverse of the old bug, where the line was cut too early. On base, `utf16be_first_line_not_merged_with_second` would print `   1 hello world\nthis is a test\n`. The fixture's text is confirmed by `tests/integration_tests.rs:2077`. So the test fails without the fix and passes with it, as the body says. The LE path and `read_line` haven't changed. I couldn't run anything here because Bash was denied, so this rests on reading the code.

**Nits**

1. **Changelog placeholder:** `CHANGELOG.md:29` says `see #XXXX`. `CONTRIBUTING.md:43` says: "Please replace `#123` with the number of your pull request (not issue)". Put in the real PR number once it's known. Basis: read

2. **Condition shape:** `src/input.rs:294-299` adds a negated compound condition to the `else if` and puts a comment inside the condition. The LE branch next to it (`src/input.rs:292-293`) is a plain one-test branch. Nesting it reads more easily: `else if content_type == Some(UTF_16BE) { if !first_line_complete { read_utf16_line(...) } }`, with the comment above the inner `if`. It's the same size, just easier to read. Basis: read

**Pre-existing**

1. **No alignment check in `read_utf16_line`:** `read_utf16_line` (`src/input.rs:382-384`) stops at any `00 0A` pair without checking that the pair starts at an even offset, so it can split a line in the middle of a character. Example: a BE line after the first one that holds U+0100 U+0A41 (bytes `01 00 0A 41`) stops after `01 00 0A`. The same happens in LE. The PR's new parity check is correct but only covers the first line. This could be a follow-up. Basis: argued (I traced the byte sequence by hand and didn't run it).

I would merge once the changelog number is filled in.

Lean: -0 lines possible
