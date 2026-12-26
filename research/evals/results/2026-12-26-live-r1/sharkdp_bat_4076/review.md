Important: 1, Nit: 0, Pre-existing: 1

## Important

**Changelog rule: the entry has a placeholder instead of a PR number**

- `CHANGELOG.md:29` (the new Bugfixes entry) ends with `see #XXXX (@cindykrafft)`. `CONTRIBUTING.md:39-44` says entries must follow `- Short description of what has been changed, see #123 (@user)` and adds: "Please replace `#123` with the number of your pull request (not issue)". `CONTRIBUTING.md:27-28` says a CI workflow checks for a suitable changelog entry. The number isn't known until the PR opens, so amend the entry right after opening. A maintainer won't merge a literal `#XXXX` into the changelog.
  Basis: read

## Pre-existing

- `src/input.rs:382-387`: `read_utf16_line` decides where a line ends from the last two bytes alone and never checks alignment. In UTF-16BE, a character ending in `0x00` (e.g. U+4E00 `一` = `4E 00`) followed by one starting with `0x0A` (e.g. U+0A05 = `0A 05`) puts `00 0A` at an odd offset. The function then splits that line in the middle of a character. The PR's first-line check at `src/input.rs:298` does test parity (`first_line.len() % 2 == 0`), so the first line is safe. Every later line still goes through the unchanged code at `src/input.rs:320-321`. This isn't blocking. If the maintainer wants the two paths to agree, the cleaner fix is to move the parity check into `read_utf16_line` itself.
  Basis: argued (I didn't run U+4E00 followed by U+0A05 through bat; the conclusion comes from reading lines 374-390)

## Notes from checking (not findings)

- **Is the fix right?** Yes. In BE, a real newline (`00 0A`) always has its `0A` at an odd offset. The 2-byte BOM is included in `first_line`, so a `read_until(b'\n')` that stops on a real newline gives an even length. If `0A` is the high byte of a character, the length is odd. If it's the low byte of something like U+4E0A (`4E 0A`), the line ends in `4E 0A`, not `00 0A`. Either way the extra read still happens, so the existing `utf16be` complicated fixture (`tests/integration_tests.rs:2093-2102`) keeps passing.
- **No-newline and EOF:** if the first line has no newline, behavior is unchanged: `read_utf16_line` returns at once when it hits EOF.
- **UTF-16LE:** untouched (`src/input.rs:292-293`). The LE path was already correct, because `read_until(b'\n')` stops on the first byte of `0A 00` and `read_utf16_line` then reads the trailing `00`.
- **Body claims:** the body says the old `utf16` test passes even with merged lines because it runs with `--plain`. That holds: `tests/integration_tests.rs:2071-2077` expects `"hello world\nthis is a test\n"`, which is identical whether or not the first two lines merge. The new test uses the same fixture with `--style=numbers`, so line numbers expose the merge. That matches CONTRIBUTING's request for regression tests in `tests/integration_tests.rs`.
- **AI policy:** `policy.md` marks it UNKNOWN because two lookups failed. The body discloses AI authorship anyway, so there's nothing to flag.

I would merge once the changelog entry has the real PR number.
