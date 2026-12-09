Important: 0, Nit: 2, Pre-existing: 0
No blocking issues

I'd merge this once the changelog placeholder is filled in.

The fix holds up. I traced `try_new` (`src/input.rs:292-301`). With a BOM, a UTF-16BE `00 0A` newline always ends at an even byte length. When `0x0A` is the low byte of another character, the read stops at an odd length; with U+4E0A (`4E 0A`) it ends at length 4 (2 BOM bytes plus `4E 0A`).

The parity check also covers the trap where a `xx 00` character is followed by a `0A xx` character, such as U+4E00 then U+0A05. The read stops on `00 0A` there too, but at odd length 5, so it keeps reading.

The UTF-16LE branch and `read_line` are untouched. The new test runs `test_UTF-16BE.txt` with `--style=numbers`, so a merged first line shows up as a missing `   2` prefix. That's the reason `utf16`, which uses `--plain`, missed it. The body names that gap and the #3369 lineage, and it discloses the AI authorship. `policy.md` lists no written AI rule for bat.

## Nits

1. **Changelog placeholder.** `CHANGELOG.md:29` says "see #XXXX". Replace it with the real PR number before merge. The neighboring entries all cite a real number.

2. **Condition reads slowly.** `src/input.rs:294-299` puts a 3-line comment between `else if` and a negated compound (`&& !(len % 2 == 0 && ends_with(..))`). A named local before the `if` chain would read faster, with the comment above it:
   ```rust
   let be_line_complete = first_line.len() % 2 == 0 && first_line.ends_with(&[0x00, 0x0A]);
   ```
   The branch then becomes `else if content_type == Some(ContentType::UTF_16BE) && !be_line_complete`. It's the same line count, so this is about readability only.

## Limits

My shell access was denied, so I read only `src/input.rs:270-340`, the diff, the body and `policy.md`. I didn't read `CONTRIBUTING.md`, `read_utf16_line`, the fixture bytes or `lean.md`, and I didn't run the test on base or on the PR. The claim that it fails on master rests on the body.

## Teaching note

This uses the **verification lens**: what tells you the change is right without trusting the code that made it?

The existing `utf16` test runs `--plain`. A merged line prints the same text as two separate lines, so that test can't see where one line ends. The new test can, because it prints line numbers.

**To check yourself**

An oracle is the independent source of truth a test compares against. `read_line` (`src/input.rs:311-322`) splits every UTF-16BE line after the first with `read_utf16_line`. The PR's new condition only decides the first line.

Write one sentence describing a test oracle built from `read_line`'s own split that would catch any future first-line divergence, for any UTF-16BE input.

Hint: compare the first line's byte length under both paths.

---

Your usage limit was reached. The review is complete apart from the limits above.
