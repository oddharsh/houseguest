Important: 0, Nit: 1, Pre-existing: 0
No blocking issues

I'd merge this. The fix works. The files path (`BufReader` over a `File`) and the in-memory `&[u8]` readers expose at least 1024 bytes on the first `fill_buf()`, so a NUL that follows an early newline is now caught. Nothing is lost from the stream, because `fill_buf()` doesn't consume bytes, so `read_until` re-reads the same buffered data. The new test confirms this by replaying the whole input. UTF-16 and BOM handling is unchanged: `content_inspector` checks for a BOM before it looks for NUL bytes, and the `read_utf16_line` follow-up still runs against the same `reader`.

The `if !inspection_prefix.is_empty()` guard at `src/input.rs:278` is needed, not just defensive. Without it, `read_until` calls `fill_buf()` a second time after EOF. On a terminal stdin, that second `read()` would wait for another Ctrl-D. `input_detection_does_not_read_twice` covers this case.

None of the consumers change: `printer.rs:271`, `printer.rs:497` and `printer.rs:515` read `content_type` the same way as before. `first_line` is still the real first line for shebang syntax detection (`assets.rs:366`). No written CONTRIBUTING or AI rule is broken, and the CHANGELOG entry follows the file's existing `Closes #…, see #… (@user)` style.

## Nits

- **Nit:** `src/input.rs:282-283`. The comment says only "a custom BufRead implementation" can expose fewer than 1024 bytes. A pipe on stdin does this too. With `some-producer | bat`, the first `read()` can return a short chunk, for example just a header line. The prefix is then cut at that chunk, and a NUL later in the first 1024 bytes is still missed, the same as before this PR. Fixing it would need a blocking read after the first line, which the PR is deliberately avoiding. So the change I'd ask for is wording only:
  - in the comment, name pipes as well as custom readers;
  - in the body, add one sentence saying that piped input that arrives in small chunks can still be classified from a shorter prefix.

  Right now the Summary says the fix "preserve[s]… streaming behavior" without stating this limit.
