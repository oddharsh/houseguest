Important: 0, Nit: 1, Pre-existing: 1

No blocking issues.

**Verification**

I couldn't run anything here because Bash was denied, so none of this is from running the tests. It comes from reading `src/input.rs`, the test file and `CHANGELOG.md`.

- **The bug is real.** On the base, `try_new` (`src/input.rs:279`) stops reading at the `0x0A` in a BE newline (`00 0A`). The BE branch then always calls `read_utf16_line`, which doesn't look at what's already in the buffer. It reads on to the next `00 0A`, so line 2 gets merged into line 1. The body's claim that the existing `utf16` test (`tests/integration_tests.rs:2071-2077`) uses `--plain` and can't see the merge is correct.
- **The new condition is right.** The first line includes the 2-byte BOM, so an even length that ends in `00 0A` means a real U+000A sitting on a character boundary. If the `00 0A` is off-boundary (for example U+4100 then U+0A41, bytes `41 00 0A 41`, giving an odd length of 5), the condition is false and the old continue-reading path still runs. The `utf16be` complicated fixture (U+4E0A, which ends in `0A` after a non-zero byte) still goes through `read_utf16_line`. UTF-16LE and EOF without a newline behave as before.
- **The new test would catch it.** `utf16be_first_line_not_merged_with_second` uses `--style=numbers` on `test_UTF-16BE.txt`, so a merged line shows up in the numbering.
- **Peer check.** `read_line`'s BE arm (`src/input.rs:320`) uses `read_utf16_line` with no alignment check, so the new condition is stricter than its peer, not looser. Nothing is skipped.

**Nit**

- `CHANGELOG.md:29`: the entry says `see #XXXX`. `CONTRIBUTING.md:43` says to "replace `#123` with the number of your pull request". It needs updating with the real number once the PR is open. Placing it at the top of Bugfixes matches the other entries.

**Pre-existing**

- `src/input.rs:382-384`: `read_utf16_line` ends a line on any `preceded_by_char, read_until_char` pair without checking it sits on a character boundary. In BE, bytes `41 00 0A 41` (U+4100 U+0A41) on any line after the first get cut between the two characters. This PR's first-line path checks the boundary and so avoids it there. The diff doesn't change this or make it worse.

The body includes an AI-use disclosure. That fits the only policy signal there is: a maintainer comment in #3576 that doesn't object to AI use, with no written rule. I would merge once the changelog number is filled in.
