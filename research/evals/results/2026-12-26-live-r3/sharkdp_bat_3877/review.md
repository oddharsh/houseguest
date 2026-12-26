Important: 0, Nit: 3, Pre-existing: 0
No blocking issues

The fix is aimed at the right place. `inspect_content_type` at `src/input.rs:344` is the only content-type check, and `try_new` is its only caller (`src/input.rs:290`), so no other code path keeps scanning just the first line. The empty-input guard at `src/input.rs:278` has a good reason: it stops a TTY stdin from needing a second Ctrl-D. The `input_detection_does_not_read_twice` test would catch it coming back, because without the guard `read_until` calls `read()` again and the `WouldBlock` error fails the `unwrap()`. The integration test matches its neighbour `header_binary` (`tests/integration_tests.rs:2254`). The changelog entry follows the CONTRIBUTING.md format ("see #123 (@user)"). Text files with a NUL after line 1 will now show as `<BINARY>`, but that is what issue #3554 asks for, and `--binary` still lets users override it. I'd merge after the nits.

**Nits**

1. **Pipes: the result depends on how input arrives.** For piped stdin, the sample is whatever the first `read()` returned, not the first 1024 bytes of the stream. Example: `(printf 'hdr\n'; sleep 0.1; printf 'x\0y') | bat`. The first chunk is `hdr\n`, which has no NUL, so the input is classified UTF-8 and the NUL goes to the terminal. That's the same as before the PR, so it isn't a regression. But the body says "inspect up to the first 1024 already-buffered bytes", and readers will take that to mean the first 1024 bytes. One sentence in the body would cover it, e.g. "for slow pipes only the first chunk is inspected."
   - The comment at `src/input.rs:282-283` also says only "a custom BufRead implementation may expose less than 1024 bytes". In fact the main way to reach that branch is the stock `BufReader` over a pipe whose first chunk ends partway through the first line. The comment should say so.

2. **The sample-picking code can be shorter** (`src/input.rs:284-290`). The `clear()` + `extend_from_slice` dance exists to keep whichever of two buffers is longer. Both start at byte 0 of the input, so it can be written as:
   ```rust
   let sample = if first_line.len() > inspection_prefix.len() { &first_line } else { &inspection_prefix };
   let content_type = inspect_content_type(&sample[..sample.len().min(CONTENT_INSPECTION_LIMIT)]);
   ```
   That also lets `inspection_prefix` drop its `mut`. The 1024 slice in that line is still needed, because otherwise the code would pass all of `first_line`, whose length has no limit. Cutting the copy in the `fill_buf` block is a separate choice: it would copy up to 8 KiB instead of 1 KiB and lean on `content_inspector`'s internal 1024 limit, so I wouldn't ask for it.

3. **Stale parameter name.** `inspect_content_type(first_line: &[u8])` at `src/input.rs:344` now receives a multi-line sample, so `first_line` is wrong. Rename it to `bytes`, which is what `has_zip_signature` already uses.

Lean: -3 lines possible
