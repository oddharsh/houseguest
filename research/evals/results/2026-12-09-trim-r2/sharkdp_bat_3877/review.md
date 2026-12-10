Important: 0, Nit: 3, Pre-existing: 0
No blocking issues

The fix looks correct. I'd merge it, though I'd ask for the comment fix in the first nit.

What I checked in `src/input.rs`:
- **Root cause:** `try_new` used to pass only `first_line` to `content_inspector`. Now it samples what `fill_buf()` returns first, up to 1024 bytes, without consuming any input, so later reads still get every byte.
- **No extra blocking read:** the only new I/O is `fill_buf()`, and `read_until` would have made that same read anyway. The `if !inspection_prefix.is_empty()` guard skips a second read at EOF. That matters for a terminal on stdin: after Ctrl-D on empty input, a second `read` would block.
- **Empty input:** `content_type` is still `None` exactly when the input is empty, so `quiet_empty` and the header logic in `printer.rs` and `controller.rs` behave as before.
- **UTF-16 and ZIP:** BOM detection runs on the same leading bytes as before, and `has_zip_signature` only checks the first bytes, so both are unchanged.
- **Tests:** the 1023/1024 boundary test, the read-back check, the single-read test and the CLI test next to `header_binary` all fail without the fix. `CONTRIBUTING.md` asks for a changelog entry and a regression test, and the PR has both.

## Nits

1. **The comment at `src/input.rs:282-283` gives the wrong reason for the fallback.** It says the fallback exists because "a custom BufRead implementation may expose less than 1024 bytes." But all three callers wrap the input in `std::io::BufReader`, at lines 241 and 248 and for stdin. The real trigger is a short first `read()`, which is normal on a pipe or terminal. For example, `producer | bat` where the first `read` returns 40 bytes with no newline: `read_until` keeps reading and `first_line` ends up longer than the sample, so the fallback is what runs. Rewording the comment to "the first read may return fewer bytes than the first line (e.g. pipes)" would keep a later maintainer from deleting a branch they think is only for custom readers.

2. **The PR body omits a limit.** For piped input, the result now depends on how many bytes the first `read()` returns. If a producer writes its first line in its own `write()`, as in `gpg --decrypt … | bat`, the sample is still just that line, and a NUL in line 2 is still missed, same as before. One sentence in the Compatibility section would cover it. Files are fine because `BufReader` fills up to 8 KiB in one read.

3. **The new integration test (`tests/integration_tests.rs:2278`) uses `--line-range=0:0`.** The `header_binary` test right above it uses `-r=0:0`. Using the same form would make the two tests easier to compare.

## Lean

These lines are the contributor's own, at `src/input.rs:12` and `src/input.rs:272-288`. `content_inspector::inspect` already stops after 1024 bytes, so cutting the sample to `CONTENT_INSPECTION_LIMIT` before calling it adds nothing. The sample could be `buffered.to_vec()`. The 7-line clear-and-copy fallback could become one line that picks the longer buffer: `let sample = if first_line.len() > inspection_prefix.len() { &first_line } else { &inspection_prefix };`. The constant would then only be needed in the boundary test, which could use a literal `1024` with a comment pointing at `content_inspector`. This is optional: the current code is correct, and the cap does stop it copying a full 8 KiB.

Lean: -6 lines possible
