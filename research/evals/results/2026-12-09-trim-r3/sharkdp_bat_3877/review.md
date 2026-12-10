Important: 0, Nit: 1, Pre-existing: 0
No blocking issues

I would merge this as is. I checked these points against the code:

- **Read order and streaming:** `fill_buf()` doesn't consume anything. On an empty buffer it does the read that `read_until` would have done anyway, so there's no extra blocking read. Bytes and line boundaries are unchanged, and `first_line` still holds exactly the first line.
- **Never sees less than before:** if the first `fill_buf` returns only a few bytes (a pipe writer sending a short first chunk), the fallback at `src/input.rs:284-288` switches to the first line whenever it's longer. So the inspected sample is always at least what the old code saw.
- **Empty input:** the `!inspection_prefix.is_empty()` guard at `src/input.rs:278` is needed. Without it an empty stdin would get a second EOF read, which on a TTY means pressing Ctrl-D twice. `input_detection_does_not_read_twice` covers this.
- **Other detection:** a UTF-16 BOM and the ZIP check (`starts_with`) both look at the same leading bytes as before. `CONTENT_INSPECTION_LIMIT = 1024` matches how far `content_inspector` scans, and the unit test checks both sides of that boundary (NUL at byte 1023 → binary, at 1024 → UTF-8).
- **Behaviour change:** a file with a NUL anywhere in its first 1 KiB is now `<BINARY>`, even if the NUL comes after line 1. That's what #3554 asks for, and the body says so.
- **Policy:** the CHANGELOG entry follows the house format ("Closes #N, see #PR (@user)"). There's an integration regression test in `tests/integration_tests.rs`, as CONTRIBUTING.md asks. There's no written AI policy, and the one maintainer comment on AI (#3576) is neutral.

## Nit

- **`src/input.rs:282-283`: the comment gives the wrong reason for the fallback.** It says "A custom BufRead implementation may expose less than 1024 bytes at a time." But every real caller wraps its input in std's `BufReader` (8 KiB). The fallback actually fires when the first `read` returns a short chunk, for example `bat` reading a pipe whose writer flushed only the first few bytes of a long first line. A wording like "the first fill_buf may return only part of the first line (e.g. a short pipe read)" would keep a later reader from deleting the block as dead code.
