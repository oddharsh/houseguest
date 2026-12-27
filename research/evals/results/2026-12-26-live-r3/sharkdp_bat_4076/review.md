No blocking issues found. I read the diff, `src/input.rs` and its `read_utf16_line` helper, the UTF-16 integration tests, CONTRIBUTING and the AI-policy sweep.

Important: 0, Nit: 2, Pre-existing: 1
No blocking issues

**The fix is correct.** In `try_new`, the first read stops at the first `\n` byte. The new check at `src/input.rs:298` skips the second read only when that first read has even length and ends in `00 0A`. With a 2-byte BOM, an even length means the last two bytes are one whole UTF-16BE character, so `00 0A` there can only be a real newline. When the first read ends mid-character (the U+4E0A case), the length is odd and the old extra read still runs. A file with no newline at all still reaches end of file cleanly through `read_utf16_line`.

**The new test would catch a regression.** On the base, `test_UTF-16BE.txt` comes out as `   1 hello world\nthis is a test\n`, which doesn't match `utf16be_first_line_not_merged_with_second` at `tests/integration_tests.rs:2105`. The existing `utf16be` test still covers the odd-length case. The test follows the pattern CONTRIBUTING points to ("you most likely want to add a test to `tests/integration_tests.rs`").

**Policy.** The project has no written AI rule. The only maintainer comment on AI use (keith-hall, #3576) is neutral. The body discloses AI use, so nothing to flag there.

### Nits

1. **The changelog entry has a placeholder: `see #XXXX`** (`CHANGELOG.md:9`). CONTRIBUTING.md says: "Please replace `#123` with the number of your pull request (not issue)". It needs the real PR number once the PR is open.

2. **The comment sits awkwardly inside the condition** (`src/input.rs:294-299`). It splits `else if content_type == Some(UTF_16BE)` from its `&& …` clause, which takes a second to read. Either of these reads better:
   - Put the comment above the `else if`.
   - Nest a plain `if !(…)` inside the BE branch.

   Same line count either way.

### Pre-existing

1. **`read_utf16_line` checks for the newline pair without checking alignment** (`src/input.rs:382-384`). It treats the input as ending a line whenever the buffer ends in the newline byte pair, even if that pair spans two characters.
   - BE example: U+4100 followed by U+0A41 is `41 00 0A 41`. The read stops after `41 00 0A`, the buffer ends in `00 0A`, and the line is wrongly split in the middle of U+0A41.
   - LE example: U+0A41 followed by U+xx00 is `41 0A 00 xx`, which splits the same way.

   The old lines hit this on every BE/LE line after the first (`read_line`, `src/input.rs:317-322`). The diff doesn't make it worse. Its own parity check (`len % 2 == 0`) shows the fix: one `buf.len() % 2 == 0` in the helper would cover every line. That belongs in its own PR.

I'd merge this once the changelog number is filled in.
