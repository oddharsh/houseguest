Important: 0, Nit: 2, Pre-existing: 0
No blocking issues

This is a small, correct fix for #3554, and I would merge it. `fill_buf()` doesn't consume anything, so `first_line` and the replayed bytes stay the same. The `!inspection_prefix.is_empty()` guard is needed: without it, `read_until` would call `fill_buf` again after EOF, which costs a second Ctrl‑D on a TTY. When the snapshot is short, the code falls back to the first line, so it never inspects fewer bytes than base did. BOM, UTF‑16 and ZIP checks still look at the same leading bytes. The integration test `header_binary_with_null_after_first_line` fails on base, where only `"packet-header\n"` is inspected and comes back as UTF_8, so it does catch a regression. The changelog entry is present and in the right section. CONTRIBUTING.md has no written AI policy, and nothing in the body reads as machine-written.

**Nits**

1. **The comment at `src/input.rs:282-283` names the wrong case.** It says "A custom BufRead implementation may expose less than 1024 bytes at a time." The usual case is stdin (`src/input.rs:212`). With a pipe, the first `read` returns whatever the writer has flushed so far. For example, `slow-producer | bat` can deliver `"hdr\n"` first and the NUL later, so the same bytes can be classified differently depending on timing. This is never worse than base, but the body's "inspect up to the first 1024 already-buffered bytes" only promises 1024 bytes for files. One line in the comment saying stdin pipes can make the snapshot short would fix this.

2. **The unit test pins `content_inspector`'s internal scan size.** `binary_detection_scans_beyond_first_line_and_preserves_input` (`src/input.rs:477-481`) asserts `UTF_8` when the NUL is at byte 1025. That checks `content_inspector`'s private 1024‑byte limit, not anything bat promises. If bat or the crate ever scans further, this test fails even though detection got better. The regression is already covered by the first half (NUL at 1023, newline at 1) together with the integration test. Delete lines 477-481.

`input_detection_does_not_read_twice` also passes on base. That's fine, because it guards against the new `fill_buf` + `read_until` pair reading twice. Just don't count it as a regression test for #3554.

Lean: -5 lines possible
