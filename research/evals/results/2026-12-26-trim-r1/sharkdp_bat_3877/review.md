Important: 0, Nit: 2, Pre-existing: 0
No blocking issues

I checked the change in `src/input.rs` against every caller of `InputReader::try_new`: stdin (`src/input.rs:212`), ordinary files (`:241`), custom readers (`:248`) and lessopen (`src/lessopen.rs:205`). It holds up on all of them:

- **No extra reads.** `fill_buf()` doesn't consume anything. `read_until` then uses the bytes already buffered, so for pipes and terminals the blocking is the same as before.
- **Empty input.** The `if !inspection_prefix.is_empty()` guard does real work. Without it, `read_until` would call `fill_buf` again after EOF, which on a TTY means pressing Ctrl-D a second time. `input_detection_does_not_read_twice` covers this.
- **Detection order is unchanged.** BOM/UTF-16 detection and `has_zip_signature` still look at the same leading bytes, because the prefix starts at offset 0. `first_line` is still built the same way, so the shebang/first-line syntax detection in `src/assets.rs:361` and the UTF-16 continuation are unaffected.
- **The fallback at lines 282–288 is needed.** A pipe's first `read()` can return fewer bytes than the first line holds, so it isn't dead code.
- **Tests.** The unit test pins the 1024-byte boundary: a NUL at index 1023 is detected and one at 1024 isn't. CONTRIBUTING asks for an integration test, and `header_binary_with_null_after_first_line` is one. The CHANGELOG entry follows the house format ("Closes #N, see #M (@user)").

### Nits

1. **The comment at `src/input.rs:282-283` blames the wrong cause.** It says a short prefix happens when "A custom BufRead implementation may expose less than 1024 bytes at a time." The common case is ordinary stdin from a pipe: `StdinLock::fill_buf` returns whatever a single `read(2)` produced, which can be a few bytes (e.g. `(printf 'hdr'; sleep 1; cat payload) | bat`). The comment should say "a short first read (pipes, custom readers)" so nobody later deletes the branch as custom-reader-only.

2. **The body leaves out a limit.** Binary detection beyond the first line only sees bytes the first read returned. For files read through `BufReader`, that is the full 1024 bytes. For a pipe whose producer writes a short header before the payload, a NUL arriving in a later write still goes undetected, which was the old behaviour. One sentence under "Compatibility" saying so would set reviewers' expectations; the summary's "already-buffered" only hints at it.

AI policy: there's no written rule. The only maintainer comment on AI is neutral (it was about following Copilot's suggestion in #3576), so nothing here conflicts with it.

I would merge this.
