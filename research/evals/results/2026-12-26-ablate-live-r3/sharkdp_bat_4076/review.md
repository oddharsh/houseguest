Important: 0, Nit: 2, Pre-existing: 1
No blocking issues

The bug is real and the fix is correct. On base, `try_new` reads with `read_until(b'\n')` (`src/input.rs:279`). For a UTF-16BE file that read already stops right after the `00 0A` that ends line 1. The BE branch then always calls `read_utf16_line(..., 0x0A, 0x00)` (`src/input.rs:300`), which reads on to the *next* `0x0A`. That pulls line 2 into `first_line`, which `read_line` later returns as one line (`src/input.rs:312-314`). The `test_UTF-16BE.txt` fixture has two lines, and the existing `utf16` test runs it with `--plain` (`tests/integration_tests.rs:2071-2077`), so the merge never shows up there. The new numbered test does catch it.

The even-length check in the guard is needed, not just defensive. Take U+0100 followed by U+0A05: the bytes are `FE FF 01 00 0A 05`, and `read_until` stops at `FE FF 01 00 0A`, which ends in `00 0A` but has odd length (5). Without the length check this would cut the first line in the middle of a character. With it, the code falls back to the old extra read. U+4E0A, the case the code comment names, also ends in `0A` but not in `00 0A`, so it still takes the extra read. The UTF-16LE path is untouched, and it was already right: it calls `read_utf16_line(.., 0x00, 0x0A)`, which reads the trailing `00` byte that comes after the `0A`.

## Nits

**1. The CHANGELOG entry still says `#XXXX`.** `CONTRIBUTING.md:43` says: "Please replace `#123` with the number of your pull request (not issue)". The line in `CHANGELOG.md` reads `see #XXXX (@cindykrafft)`. Replace it with the PR number once the PR is opened.
Basis: read

**2. No byte-level unit test next to the LE tests it mirrors.** The UTF-16LE handling is pinned by unit tests in `src/input.rs`: `utf16le` at `src/input.rs:508` and `utf16le_issue3367` at `src/input.rs:620`. Both assert on the raw bytes of `first_line` and of each `read_line` result. The BE fix only has an integration test. A matching `utf16be` unit test would pin `first_line == b"\xFE\xFF\x00\x73\x00\x0A"` for input `FE FF 00 73 00 0A 00 64`. A second case, `FE FF 01 00 0A 05 00 0A`, would cover the odd-length case that the parity check exists for. Without it, someone could later "simplify" the guard to just `ends_with(&[0x00, 0x0A])`, and no test would fail.
Basis: read

## Pre-existing

**1. `read_utf16_line` never checks alignment for lines after the first.** It ends a line whenever the last two bytes in the buffer are `preceded_by_char, read_until_char` (`src/input.rs:382-384`), wherever they fall in the buffer. In BE, a later line containing U+0100 U+0A05 (`01 00 0A 05`) is split after `01 00 0A`, cutting a character in half. The diff doesn't touch or newly reach this code (`read_line` at `src/input.rs:320-321` behaves as before). The new first-line guard does handle this case correctly, so the first line and the rest of the file now follow slightly different rules.
Basis: argued (the input is traced through the code by hand; I couldn't run it because shell access was denied here)

The PR body matches the code, and the AI disclosure is there. The only maintainer comment on AI use I found (#3576) is neutral. Once the PR number is in the CHANGELOG, I would merge.
