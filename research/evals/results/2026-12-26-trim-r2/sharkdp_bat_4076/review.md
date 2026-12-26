I've finished reading the diff, the surrounding code and the CI workflows. Here's the review.

Important: 1, Nit: 1, Pre-existing: 0

The code change is correct. The one blocking item is a placeholder in the changelog line.

### Important

**The changelog entry will fail the required CI check**
- `CHANGELOG.md:29` says `see #XXXX (@cindykrafft)`.
- `.github/workflows/require-changelog-for-PRs.yml:33` runs `grep "#${PR_NUMBER}\\b.*${PR_SUBMITTER}\\b"` on the lines the PR adds to `CHANGELOG.md`. `#XXXX` never matches a real PR number, so "Check for changelog entry" fails on this PR.
- `CONTRIBUTING.md` ("Changelog entry format") asks contributors to "replace `#123` with the number of your pull request".
- The fix is to swap `#XXXX` for the PR number once it exists, and keep `@cindykrafft` in the entry.
- Holds if: the PR is submitted by the GitHub account `cindykrafft`. The check also greps for the submitter's login.

### Nit

- **No unit test for the BE first-line case.** The UTF-16LE reading path has unit tests in `src/input.rs` (`utf16le` at line 508, `utf16le_issue3367` at line 620), but this BE fix only gets an integration test. A unit test like `utf16le_issue3367` would check `reader.first_line == FE FF 00 'h' … 00 0A` directly. That pins the exact bug, where `try_new` reads one line too many, without going through the printer. The integration test still catches it, so this doesn't block the merge.

### What I checked and found sound

- **The bug is real.** `read_utf16_line` (`src/input.rs:374-390`) always calls `read_until` before it checks whether `buf` already ends in `00 0A`. So when the first `read_until(b'\n')` already ended on a newline, the old BE branch read a whole second line into `first_line`.
- **The new condition is exact.** `content_inspector` only detects UTF-16BE from the 2-byte BOM, so every code unit starts at an even offset.
  - With an even length, the last byte read is a low byte. An ending of `00 0A` is then exactly the code unit U+000A.
  - With an odd length, the `0x0A` was a high byte (e.g. U+0A00–U+0AFF). The code then falls through to `read_utf16_line` as before.
  - Surrogates have high bytes `D8`–`DF`, so they can't produce a false match.
  - If the file ends without a newline, `read_utf16_line` hits EOF straight away. Nothing changes there.
- **No other paths need the same check.** UTF-16LE's first read stops at the `0A` of `0A 00`, so it really does need the continuation read, and the PR leaves it alone. The `read_line` BE branch starts with an empty `buf`, so it can't double-read.
- **The body's claims hold.** The existing `utf16` test uses `--plain` on `test_UTF-16BE.txt` and expects `"hello world\nthis is a test\n"`. Two merged lines print that same text, which is why it never caught the bug. The new test with `--style=numbers` does catch it.
- **The AI disclosure is fine.** The body includes it, and the only maintainer AI comment in `policy.md` is neutral.

No lean findings: the added condition and its comment are the minimum the fix needs.

Once the changelog number is filled in, I would merge.
