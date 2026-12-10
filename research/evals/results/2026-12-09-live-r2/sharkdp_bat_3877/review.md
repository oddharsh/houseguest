Important: 0, Nit: 2, Pre-existing: 0
No blocking issues

I would merge this. The fix is small and sits in the right place, `try_new`. Calling `fill_buf()` before `read_until` doesn't consume input. The `!inspection_prefix.is_empty()` guard keeps empty input from triggering a second `read()`, and `input_detection_does_not_read_twice` fails if that guard is removed: the `WouldBlock` error comes back through `unwrap`. A BOM sits at byte 0, so UTF-16 handling doesn't change, and the ZIP check still runs on the same leading bytes. The CHANGELOG entry uses the same format as its neighbours (`Closes #N, see #PR (@user)`). The integration test copies `header_binary`. Nothing in CONTRIBUTING.md is broken. There's no written AI policy, and the only maintainer comment about AI (keith-hall on #3576) doesn't push back on it.

## Nits

**1. The fallback block has no test, and its comment names the wrong case (`src/input.rs:282-288`).**
- **No test covers it:** Every new test passes either a `&[u8]` or a `BufReader` whose first `fill_buf()` already holds the whole input. So `first_line_prefix_len > inspection_prefix.len()` is never true in any test, and you could delete the block with every test still passing.
- **It can happen in practice:** bat puts stdin in a std `BufReader`, and a pipe's first `read()` can return fewer bytes than the first line. Example: the first read returns 10 bytes, the first line is 2000 bytes long, and there's a NUL at byte 500. The base code says BINARY. Without this block the result would be UTF_8.
- **The comment is off:** it says "A custom BufRead implementation may expose less than 1024 bytes". The real case is a short `read()` from a pipe under bat's own `BufReader`, so the comment should say that.
- **Fix:** add a test that copies the `OneRead` pattern but hands out the data in small chunks.

**2. Lean: pick the slice instead of rebuilding the buffer (`src/input.rs:284-290`).**
The PR's own comment at line 268 says content_inspector scans at most 1024 bytes, so capping `first_line` to `CONTENT_INSPECTION_LIMIT` again and copying it over `inspection_prefix` with `clear`/`extend_from_slice` isn't needed:
```rust
let sample = if first_line.len() > inspection_prefix.len() { &first_line } else { &inspection_prefix };
let content_type = inspect_content_type(sample);
```
`inspection_prefix` can then drop its `mut`. Keep the cap at line 274, since it limits the copy taken from the 8 KiB buffer.

Lean: -4 lines possible
