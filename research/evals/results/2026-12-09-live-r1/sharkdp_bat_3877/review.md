I found no blocking issues. The fix is small and correct, and the tests catch both regressions that matter.

Important: 0, Nit: 3, Pre-existing: 0
No blocking issues

**What I checked**
- **Byte order:** `fill_buf()` doesn't consume anything, and `read_until` then reads from the same buffer. No bytes are lost or reordered, and `binary_detection_scans_beyond_first_line_and_preserves_input` reads everything back to confirm it.
- **Empty-input guard (`src/input.rs:278`):** it's needed because the new `fill_buf` adds a read. On empty input, the old `read_until` would read again after EOF. On an interactive stdin that means a second Ctrl-D, and the `OneRead` test would fail with `WouldBlock`. So the test catches this regression.
- **UTF-16:** detection works off the BOM, and the `utf16le*` tests still go through `first_line` unchanged.
- **AI policy:** `policy.md` shows no written AI rule, and the only maintainer comment (#3576) is neutral. Nothing to cite.
- **Changelog:** the entry follows the existing format ("Closes #N, see #M (@user)", as in CHANGELOG.md:12 and :19).

**Nits**

1. **The fallback at `src/input.rs:282-288` has no test, and its comment names the wrong case.** The comment blames "a custom BufRead implementation". The real trigger is a pipe whose first chunk is short. For example, `(printf 'abc'; sleep 1; printf 'def\0\n') | bat`: `fill_buf` returns 3 bytes, the first line is longer, and the fallback is the only thing keeping the old result (BINARY). Every new test uses `&[u8]` or `BufReader` over a single chunk, so the prefix always contains the first line. If you delete lines 284-288, all tests still pass. Either change the comment to name the stdin case, or add one test with a `Read` that returns `b"abc"` and then `b"def\0\n"`.

2. **The body leaves out a user-visible change.** Text that has a NUL somewhere in its first 1 KiB, but not on line 1, now gets the binary treatment. On a terminal, `printf 'a\nb\0c' | bat` used to print the text; now it prints a "Binary content ... will not be printed" warning. That's what #3554 asks for, and it matches how git and grep behave, but say it in the Compatibility section so the maintainer doesn't have to work it out.

3. **The integration test duplicates the unit test.** `tests/integration_tests.rs:2267-2285` checks the same thing as the unit test at `src/input.rs:435`: a NUL after line 1 means BINARY. The existing `header_binary` test already covers the `<BINARY>` header for files. Not merge-blocking; the unit test is enough.

**Lean**

`content_inspector::inspect` already caps its scan at 1024 bytes. So the copy, the `CONTENT_INSPECTION_LIMIT` constant and the clear/extend block can go: inspect the buffered slice where it is, and only inspect again if the first line turns out longer:

```rust
let (buffered_len, mut content_type) = {
    let buffered = reader.fill_buf()?;
    (buffered.len(), inspect_content_type(buffered))
};
let mut first_line = vec![];
if buffered_len > 0 {
    reader.read_until(b'\n', &mut first_line)?;
}
// A short first read from a pipe may stop mid-line; keep the old first-line check then.
if first_line.len() > buffered_len {
    content_type = inspect_content_type(&first_line);
}
```

This drops the const, the `to_vec` and the four-line clear/extend, and each line stays as easy to read. The tests would use a literal `1024`.

I'd merge this as is, or after the comment fix in Nit 1.

Lean: -6 lines possible
