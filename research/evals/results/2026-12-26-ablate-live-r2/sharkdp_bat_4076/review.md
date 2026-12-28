Important: 1, Nit: 0, Pre-existing: 1

I couldn't run anything because Bash was denied in this session. Everything below comes from reading the code, so I didn't run the new test or the reproduction in the body.

The fix itself is correct. Before the change, `try_new` read the first line with `read_until(b'\n')` (`src/input.rs:279`). For UTF-16BE that read already ends on the `00 0A` newline, and then `read_utf16_line(..., 0x0A, 0x00)` (`src/input.rs:300`) kept reading up to the next `00 0A`, so line 2 got merged into line 1. The new `len % 2 == 0` check is right. UTF-16 is only detected when there's a 2-byte BOM, and every character is 2 bytes, so a real newline always ends at an even length. An odd length means the `0A` was the low byte of another character, such as U+4E0A in `test_UTF-16BE-complicated.txt`, which the existing `utf16be` test still covers. UTF-16LE can't hit this, because its `read_until` always stops at `0A` before the `00`. The new integration test follows the pattern of its neighbours (`utf16le` and `utf16be` at `tests/integration_tests.rs:2081-2102`).

### Important

**CI / changelog: the entry has a placeholder PR number, so the required Changelog check fails**

- `CHANGELOG.md:29` (added line): `... see #XXXX (@cindykrafft)`.
- `.github/workflows/require-changelog-for-PRs.yml:33` runs `grep "#${PR_NUMBER}\\b.*${PR_SUBMITTER}\\b" <<< "$ADDED"`. A literal `#XXXX` never matches a real PR number, so this check stays red until the line is changed to the real number. `CONTRIBUTING.md:27-28` says: "a CI workflow verifies that a suitable changelog entry is added. If such an entry is missing, the workflow will fail." This PR changes how `bat` behaves, so it does need an entry (`CONTRIBUTING.md:14-16`).
- Fix: once the PR is open, replace `#XXXX` with the real PR number. The handle `@cindykrafft` also has to match the GitHub login that opens the PR.
- Holds if: the PR is opened under a login and number that don't already match the placeholder, which is true for any real number.
- Basis: read

### Pre-existing

**Lines 2 and later in UTF-16BE can still be split mid-character, which is the same gap this PR closes for line 1**

- `read_utf16_line` (`src/input.rs:376-387`) ends a line as soon as the buffer ends in `00 0A`, without checking alignment.
- Example: a later line containing U+4E00 (一) followed by a Gurmukhi letter such as U+0A05 has the bytes `4E 00 0A 05`. The read stops after `4E 00 0A`, which splits U+0A05 across two lines.
- `read_line` (`src/input.rs:320-321`) goes through this helper for every line after the first. After this PR, line 1 gets the parity check and the remaining lines don't.
- This is outside the diff and not made worse by it. If it's worth fixing, it belongs in a separate PR that tracks the running length inside `read_utf16_line`.
- Basis: read

I would merge this once the changelog number is filled in.
