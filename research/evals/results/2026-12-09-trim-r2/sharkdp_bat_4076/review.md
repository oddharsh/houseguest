I've finished reading the diff, the code around it and the tests, and here is the review.

Important: 0, Nit: 1, Pre-existing: 1
No blocking issues

**What I checked**

- **The fix is correct.** In `src/input.rs:298` the new test is `first_line.len() % 2 == 0 && first_line.ends_with(&[0x00, 0x0A])`. That holds only when the last two bytes form one aligned UTF-16 unit, U+000A (a newline).
  - **Why the even-length check works:** `first_line` comes straight from `read_until` at the start of the input. It still holds the 2-byte BOM (`FE FF`), so an even length means the line ends on a unit boundary.
  - **The even-length check is needed.** Without it, U+0100 followed by U+0A05 reads as `FE FF 01 00 0A`. That is 5 bytes ending in `00 0A`, and the line would wrongly stop in the middle of a character.
  - **The U+4E0A case still works.** `FE FF 4E 0A` doesn't end in `00 0A`, so the code still falls through to `read_utf16_line`. The existing `utf16be` test on `test_UTF-16BE-complicated.txt` covers this.
  - **No BOM, no change.** I'm assuming the content-type check only reports UTF-16BE when a BOM is present (I didn't run it). If so, the new branch can't misfire on BOM-less input.
- **The new test hits the bug.** `utf16be_first_line_not_merged_with_second` (`tests/integration_tests.rs:2105`) runs `test_UTF-16BE.txt` with line numbers. The old `utf16` test ran that file with `--plain`, where two merged lines print the same text as two separate ones. The body explains this correctly.
- **Policy.** There's a changelog entry under Bugfixes, as CONTRIBUTING.md asks. Adding an integration test follows the "Regression tests" section. The repo has no written AI rule. The one maintainer comment in policy.md (#3576) is neutral to positive about AI suggestions, and the body discloses AI use.
- **Lean.** The change is one condition plus a comment, with nothing to cut.

**Nit**

- **Changelog placeholder.** `CHANGELOG.md:29` says "see #XXXX". CONTRIBUTING.md (section "Changelog entry format") says: "Please replace `#123` with the number of your pull request". Replace it with the real number once the PR is open, or the maintainer will have to ask.

**Pre-existing**

- **Later lines can still split a character.** `read_utf16_line` (`src/input.rs:382-388`) ends a line on any `00 0A` / `0A 00` pair without checking the pair is aligned to a 2-byte unit. That affects every line after the first. Example: a UTF-16BE line holding U+0100 then U+0A05 (`01 00 0A 05`) is cut after `0A`, splitting U+0A05 across two lines. The LE path has the same problem with `0A 00` when a unit ends in `0A` and the next starts with `00`. The PR's first-line check is stricter than this helper, but the PR doesn't make the helper worse. It's worth a follow-up, not a blocker here.

I would merge once the PR number replaces `#XXXX`.
