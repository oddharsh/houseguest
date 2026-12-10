I've finished reading the diff, the code around it and the tests, and found nothing that blocks the merge. The full review follows.

Important: 0, Nit: 1, Pre-existing: 1
No blocking issues

The fix is correct. With the BOM in place, UTF-16BE code units start at even byte offsets. So `first_line` having an even length and ending in `00 0A` means the last code unit really is U+000A, and the extra `read_utf16_line` call (`src/input.rs:294-301`) can safely be skipped. The parity check also covers a case where the bytes `00 0A` cross two characters. For example, U+4100 followed by U+0Axx gives `FE FF 41 00 0A …`: `read_until` stops at length 5, which is odd, so reading goes on as it should. The existing `utf16be` test still exercises the U+4E0A case (`4E 0A`, even length, but not `00 0A`). The new test fails on base for the reason the body gives: the `utf16` test uses `--plain`, where two merged lines print the same text. It follows the pattern of the `utf16le`/`utf16be` tests next to it. The UTF-16LE branch is unchanged.

**Nit**

- `CHANGELOG.md:9`: the entry ends with `see #XXXX`. CONTRIBUTING.md says: "Please replace `#123` with the number of your pull request". Replace the placeholder with the real PR number once it exists, or the changelog CI check may flag it.

**Pre-existing**

- `src/input.rs:368-392`: `read_utf16_line` only checks that the last two bytes are `preceded_by_char, read_until_char`. It never checks that they sit on a code-unit boundary. So in UTF-16BE, every line after the first is split in the middle of a character when U+xx00 is followed by U+0Ayy. For example, `Āਅ` (U+0100 U+0A05) is the bytes `01 00 0A 05`, and the line breaks after `0A`. The PR's new check in `try_new` gets this right for the first line only. It's not a reason to hold this PR, but the same parity check could go into the shared helper in a follow-up.

I would merge this once the changelog number is filled in.
