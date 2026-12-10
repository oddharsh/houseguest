Important: 0, Nit: 1, Pre-existing: 0
No blocking issues

The fix does what the issue asks. Before this PR, `content_inspector` looked only at the first line. Now `try_new` checks up to 1024 bytes that are already buffered, without consuming them, before it splits off the first line. I checked the edge cases against the code:

- **Byte order:** `fill_buf` doesn't consume anything, so `read_until` still produces the same `first_line`, and lines replay in the same order. The unit test at `src/input.rs:435` confirms this byte for byte.
- **Empty input:** skipping `read_until` when the prefix is empty (`src/input.rs:278`) is needed. Without it, `BufReader` would call `read` again after the 0-byte read, so a TTY stdin would need a second Ctrl-D. `input_detection_does_not_read_twice` covers this.
- **Short reads:** a pipe can hand back a small first chunk with no newline in it. The fallback at `src/input.rs:284-288` handles that by inspecting `first_line` if it's longer. That keeps the old detection instead of making it worse, so the code needs to stay.
- **Encodings and ZIP:** UTF-16 BOM handling and the ZIP check work on a byte prefix that starts at offset 0, so they behave as before.
- **`--unbuffered`:** `try_new` already blocked until the first newline, and it still blocks the same way.
- **Callers:** stdin, file, custom reader and lessopen (`src/lessopen.rs:205`) all go through `try_new`, so the fix applies to every input path.
- **House rules:** the changelog entry matches the format in `CONTRIBUTING.md`, including the "Closes #…, see #…" form used by its neighbors. The integration test follows `header_binary` and `header_zip_file_is_binary`. No written AI policy applies.

I didn't run the build or tests. The "455 passed" figure is from the PR body, not checked here.

## Nits

- **`src/input.rs:282-283`: the comment gives the wrong reason for the fallback.** It says "A custom BufRead implementation may expose less than 1024 bytes at a time." All callers wrap their input in `BufReader` with the 8 KiB default, or pass stdin. The real case is a pipe whose first `read` returns a short chunk with no newline, for example a writer that sends 512-byte blocks. If the comment named that case, nobody would later delete this block as dead code for a hypothetical custom reader.

I would merge this, with or without the comment tweak.
