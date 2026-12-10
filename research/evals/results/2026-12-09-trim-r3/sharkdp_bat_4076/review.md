Important: 0, Nit: 1, Pre-existing: 1
No blocking issues

The fix is correct. In `InputReader::try_new` (`src/input.rs:279`), `read_until(b'\n')` stops at the first `0x0A` byte. For a UTF-16BE file with a BOM, that byte is the second half of `00 0A` at an even offset. The old BE branch then always called `read_utf16_line` (`src/input.rs:374–389`), which does at least one more `read_until(0x0A)` before checking how the buffer ends. That is how line 2 got pulled into line 1. The new check skips that read only when the buffer is even-length and ends in `00 0A`. Since the BOM is 2 bytes, an even length means the `00 0A` is a whole code unit, i.e. a real newline. If the `0x0A` is part of another character (such as U+4E0A, `4E 0A`), the buffer either has odd length or doesn't end in `00 0A`, so the old path still runs. That keeps `utf16be` (`test_UTF-16BE-complicated.txt`) passing. The LE branch is untouched.

The new integration test `tests/integration_tests.rs:2104` is the right regression test. Using `--style=numbers` exposes the merge that the existing `--plain` assertion at `:2071–2077` hides.

The body is accurate. It explains the cause and why the existing tests missed it, mentions the overlap with #3763, and includes an AI disclosure. The only AI-related maintainer comment in `policy.md` (keith-hall on #3576) doesn't push back on AI use.

### Nits

- **`CHANGELOG.md:9`**: The entry says `see #XXXX`. Before this is ready, replace it with the real PR number, as the other entries do.

### Pre-existing

- **`src/input.rs:382–388`** (`read_utf16_line`, not changed by this diff): The end-of-line check looks at the last two bytes of the buffer without checking alignment. That's the same check the PR adds in `try_new`. So in UTF-16BE, `read_line` can still split a line in the middle of a character. Example: U+0100 followed by U+0A01 is the bytes `01 00 0A 01`. `read_until(0x0A)` stops after `01 00 0A`, the buffer ends in `00 0A` at an odd length, and the line is split there. The PR doesn't reach this path or make it worse, so it could be a follow-up: the same even-length check could go inside `read_utf16_line`.

I would merge once the changelog placeholder is filled in.
