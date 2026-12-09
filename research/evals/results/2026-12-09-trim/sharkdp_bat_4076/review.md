Important: 0, Nit: 2, Pre-existing: 1
No blocking issues

I couldn't run anything here because Bash was denied. The findings below come from reading `src/input.rs`, the tests, and CONTRIBUTING. The body says the new test fails on master and `cargo test`, fmt, and clippy are clean; I haven't seen that output.

**What I checked against the body.** The bug is real. `try_new` reads up to the first `\n` byte at `src/input.rs:279`. For `FE FF 00 68 ... 00 0A`, that read stops exactly at the end of line 1. The BE branch then calls `read_utf16_line(.., 0x0A, 0x00)`, which reads on to the next `0x0A` and pulls line 2 into the first line.

The new guard at `src/input.rs:298` is correct on the cases I traced:
- **U+4E0A** (`4E 0A`): the last 2 bytes aren't `00 0A`, so it keeps reading, as it did before.
- **U+4E00 then U+0A01** (`4E 00 0A 01`): the first read stops at odd length 5, which counts the 2-byte BOM. The `% 2` check catches this and keeps reading.
- **No newline before EOF**: the guard fails, and `read_utf16_line` returns at EOF.

The body's explanation of why the existing tests miss the bug is accurate. `utf16` runs `test_UTF-16BE.txt` with `--plain` (`tests/integration_tests.rs:2071-2077`), where a merged line prints the same text. `utf16be` uses the `-complicated` fixture.

## Nits

- **`CHANGELOG.md:29`**: the entry still says `see #XXXX`. CONTRIBUTING.md:43 asks for the PR number. Fill it in once the PR is open.
- **`src/input.rs:294-299`**: the condition is a negated compound, with a comment wedged between `else if` and `&&`. The neighboring branches are one-line equality checks. A named local reads more easily: `let first_line_complete = first_line.len() % 2 == 0 && first_line.ends_with(&[0x00, 0x0A]);`, with the comment above it. It's a readability preference, and I'd merge as is.

## Pre-existing

- **`src/input.rs:382-387`**: `read_utf16_line` checks only the last 2 bytes and never their alignment. For every line after the first, BE input `4E 00 0A 01` (U+4E00 followed by U+0A01) ends the "line" at an odd offset and splits a character. LE has the same exposure through `0A 00` across a character boundary. The PR's new guard does check parity, so the first line is now stricter than every other line. The diff doesn't reach this code, so it belongs in a separate issue.

Lean: -1 line possible. The test comment at `tests/integration_tests.rs:2106` restates the test name.

I'd merge this once the `#XXXX` is filled in.

---

**Teaching note.** The guard encodes an invariant: a UTF-16 byte offset is meaningful only at even positions, counted from the BOM. The contributor stated that invariant in 1 place (the new `% 2`), while `read_utf16_line` assumes it silently and gets it wrong. That's lens 1 (find-and-replace): "every check that ends a UTF-16 line on 2 bytes" should go through one helper that checks alignment too. Then the first-line path and the per-line path can't drift apart again, as they had here.

**To check yourself**

Background: in `read_line` (`src/input.rs:311-322`), every line after the first starts with an empty `buf`, and BOM-aligned code units begin at even offsets *within the file*. The first line includes the 2-byte BOM, so its local offsets match file offsets. Each later line starts wherever the previous line ended.

Where to look: suppose `read_utf16_line` were fixed to require `buf.len() % 2 == 0` before accepting `00 0A`. Trace what that does to line 2 if line 1 had ended at an odd offset.

Would a per-line `buf.len() % 2 == 0` check be enough to fix the pre-existing bug, and why?

Hint: ask whether the parity of `buf.len()` alone tells you the parity of the file offset, once one line has ended misaligned.
