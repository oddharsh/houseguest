Important: 0, Nit: 2, Pre-existing: 0
No blocking issues

I'd merge this once the body names the limit below. The fix is small and sits in the one place it needs to (`InputReader::try_new`). Taking the bytes from `fill_buf()` doesn't consume anything, so the bytes `read_line` hands back are the same bytes as before. The empty-input guard at `src/input.rs:278` is right: an empty `fill_buf()` means EOF, so calling `read_until` again would only issue a second `read`. That is the case `input_detection_does_not_read_twice` tests.

The fallback at `:284-288` is also needed. Without it, a reader whose first `read` returns only a few bytes would leave fewer bytes to inspect than the base did when the first line is long.

`binary_detection_scans_beyond_first_line_and_preserves_input` fails on base, because the NUL is on line 2. The integration test copies the shape of `header_binary`, which is what CONTRIBUTING.md asks for. The changelog entry follows CONTRIBUTING.md's format ("Short description …, see #123 (@user)") and uses the PR number.

There's no written AI policy. The only maintainer comment in `policy.md` (#3576) treats Copilot review suggestions as useful, so nothing there applies.

## Nits

**1. The body leaves out that the fix depends on how much one read returns, so piped input can still be misclassified.**
`src/input.rs:272-275` only looks at what the first `read` happened to buffer. That covers ordinary files, where `BufReader::new(file)` (`src/input.rs:241`) fills up to 8 KiB in one read, and that is the case in #3554. It does not cover stdin (`src/input.rs:212`), LESSOPEN output (`src/lessopen.rs:205`), or custom readers.
- Concrete case: `{ printf 'hdr\n'; sleep 1; printf 'x\0y\n'; } | bat`. The first read returns only `hdr\n`, so the input is still classified as UTF-8.
- The same bytes from a single write are classified as binary. For pipes, the result depends on how the writer splits its writes.
- This is a fair trade for not blocking on a second read (the body says why it avoids one), but "Fixes #3554" reads as unconditional. One sentence in the body would cover it, e.g. "Piped input is only inspected as far as the first read returned; a producer that writes the first line separately can still be detected as text."

**2. The second half of `binary_detection_scans_beyond_first_line_and_preserves_input` pins the limit itself.**
`src/input.rs` (new test, the last assert) requires a NUL at byte 1025 to give `Some(ContentType::UTF_8)`. That tests a limit of `content_inspector`, not anything the issue asked for. If bat later inspects more bytes, which would be an improvement, this assert fails for no reason. Dropping the last four lines keeps the regression check and loses nothing.

Lean: -2 lines possible. Drop the tail of the test (Nit 2). At `src/input.rs:286-287`, `inspection_prefix = first_line[..first_line_prefix_len].to_vec();` replaces the `clear()` + `extend_from_slice` pair and reads the same.
