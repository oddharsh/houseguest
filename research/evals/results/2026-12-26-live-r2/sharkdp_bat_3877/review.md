Important: 0, Nit: 3, Pre-existing: 0
No blocking issues

I'd merge this once the nits are handled. The fix is small and sits where it should, in `InputReader::try_new`. It peeks with `fill_buf()` and doesn't consume anything, so the bytes the reader replays don't change. The new integration test follows the same pattern as `header_binary`, the neighbouring test at `tests/integration_tests.rs:2254`. The changelog entry follows the CONTRIBUTING.md format ("Short description …, see #123 (@user)"), and `Closes #NNN` appears 16 times in the existing CHANGELOG. The written policy has no AI rule, and nothing in the body reads as machine-generated.

I checked the empty-input path. Without the `is_empty()` guard at `src/input.rs:278`, `read_until` would call `read()` a second time after EOF, and `input_detection_does_not_read_twice` catches that. All four callers of `try_new` (`input.rs:212`, `:241`, `:248`, `lessopen.rs:205`) pass a `BufRead` with an 8 KiB buffer, so the snapshot sees the full 1024 bytes whenever the first `read()` returns that much.

**Nits**

1. **The detection could be leaner, `src/input.rs:272-290`.** `content_inspector::inspect` already stops after 1024 bytes, so neither the copy (`to_vec`), the `clear`/`extend_from_slice` fallback, nor the `CONTENT_INSPECTION_LIMIT` constant is needed. You can inspect the borrowed buffer directly and keep only its length:
   ```rust
   let (buffered_len, mut content_type) = {
       let buffered = reader.fill_buf()?;
       (buffered.len(), inspect_content_type(buffered))
   };
   let mut first_line = vec![];
   if buffered_len > 0 {
       reader.read_until(b'\n', &mut first_line)?;
   }
   if first_line.len() > buffered_len {
       content_type = inspect_content_type(&first_line);
   }
   ```
   The behaviour is the same, it saves a copy of up to 1 KiB, and about 8 lines go. The test can use a literal `1024`.

2. **The comment at `src/input.rs:282-283` names the wrong case.** It says "A custom BufRead implementation may expose less than 1024 bytes". In practice the short buffer comes from stdin (`input.rs:212`, a `StdinLock`) or a lessopen pipe when the first `read()` returns a partial chunk. Both use the standard 8 KiB buffer; nothing custom is involved. The same case limits the fix: when a pipe's first chunk is short and holds a newline, a NUL that arrives in a later chunk still goes undetected. The body's "already-buffered" covers this. One sentence naming piped stdin would make the limit explicit for the reader.

3. **The test locks in a library internal, `src/input.rs:449-453`.** The second half of `binary_detection_scans_beyond_first_line_and_preserves_input` asserts that a NUL at offset 1024 is classified as `UTF_8`. That's `content_inspector`'s private scan window, not behaviour bat promises. If the dependency widened its window, this test would fail even though nothing in bat broke. The first half (NUL at 1023 after an early newline, plus the byte-exact replay) is what catches a regression of #3554. Drop the second half, or move it into its own test with a comment saying it documents the upstream limit.

Lean: -8 lines possible
