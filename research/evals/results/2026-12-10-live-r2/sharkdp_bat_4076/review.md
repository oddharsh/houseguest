Important: 1, Nit: 2, Pre-existing: 1

The fix is correct. In a UTF-16BE file the BOM is 2 bytes and every character is 2 bytes. So the first `read_until(b'\n')` stops on a real newline (`00 0A`) only when it has read an even number of bytes. The parity check tells a real newline apart from a `0x0A` byte that is half of some other character. For example, `一` followed by `ਅ` is `4E 00 0A 05`, and the read stops after an odd number of bytes. I also checked the case where the first read hits end of file without a newline: the buffer doesn't end in `00 0A`, so the old full read still runs.

The body says the `else if` branch came from #3369, and `CHANGELOG.md:149` confirms that. Without the fix, the new test would print `   1 hello world\nthis is a test\n`, so it does catch the regression. No REVIEW.md or reviewer prompt exists under `.github`. The repo has no written AI policy, and the body discloses that an agent wrote the change.

## Important

**1. The changelog entry still has a placeholder PR number.** `CHANGELOG.md:29` says `see #XXXX (@cindykrafft)`.
- The rule is in `CONTRIBUTING.md`, under "Changelog entry format": "Please replace `#123` with the number of your pull request (not issue) and `@user` by your GitHub username."
- Fix: put the real PR number in once the PR is open. This is the only thing I'd ask for before merging.

## Nit

**1. The comment sits in the middle of the condition.** At `src/input.rs:294-299`, the three comment lines are placed between `else if content_type == Some(UTF_16BE)` and `&& !(…)`, so the condition is split across a comment.
- A nested check reads more easily: `} else if content_type == Some(ContentType::UTF_16BE) { // comment \n if !(…) { read_utf16_line(…)?; } }`.
- Another option is to name the test: `let be_first_line_complete = first_line.len() % 2 == 0 && first_line.ends_with(&[0x00, 0x0A]);`. Either way, the double negative goes away.

**2. The new test covers the BOM file only through the binary.** This bug is about what `InputReader::try_new` puts in `first_line`.
- `src/input.rs` already has unit tests at the reader level for UTF-16LE (`utf16le` at :508 and `utf16le_issue3367` at :620), but none for BE.
- A small BE unit test asserting `reader.first_line == b"\xFE\xFF\x00h\x00i\x00\n"` would pin the exact contract.
- The integration test is acceptable as it stands, since CONTRIBUTING points people to `tests/integration_tests.rs`.

## Pre-existing

**1. `read_utf16_line` ignores character boundaries.** At `src/input.rs:382-384` it treats any `00 0A` at the end of the buffer as a line ending, without checking that the pair starts on a 2-byte boundary.
- From line 2 onward, `一ਅ` (`4E 00 0A 05`) gets split in the middle of a character.
- The new first-line guard does check parity, so the first line and later lines now handle that input differently.
- The diff doesn't make this worse, and it belongs in its own PR.

I'd merge this once the PR number is filled in.
