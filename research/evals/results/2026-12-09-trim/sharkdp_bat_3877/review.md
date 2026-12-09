Important: 0, Nit: 2, Pre-existing: 0
No blocking issues

I read the diff against `src/input.rs` at HEAD, its callers (`Input::open` wraps every source in an 8 KiB `BufReader`), the neighboring tests, and the CHANGELOG rules in `CONTRIBUTING.md`. As a bat maintainer I would merge this.

### Why it holds up

- **The sample only grows.** Both `inspection_prefix` and `first_line` start at byte 0 of the stream, and the code keeps whichever is longer (capped at 1024). That means `content_inspector` always sees at least the bytes it saw on base. Text that was detected as UTF-8 before can only flip to BINARY when a NUL or a `%PDF` magic shows up in the first 1024 bytes, and that's the fix.
- **No extra blocking read.** `fill_buf` on a `BufReader` is the same read that `read_until` would have done. The `if !inspection_prefix.is_empty()` guard skips the second `fill_buf` on empty input, which would otherwise hit the source again (and on a tty, wait for a second Ctrl-D). `input_detection_does_not_read_twice` pins that guard through its `""` case.
- **The tests prove the fix.** `binary_detection_scans_beyond_first_line_and_preserves_input` checks both sides of the 1024 limit (a NUL at 1023 means binary, a NUL at 1024 means UTF-8) and checks that the replayed bytes match the input. On base, `header_binary_with_null_after_first_line` would print `File: encrypted.gpg` with no `<BINARY>` tag, because base only inspected `packet-header\n`.
- **The CHANGELOG entry follows the house format.** `Closes #3554, see #3877 (@Matei02355)` matches the entries on lines 12, 15, and 19.

### Nits

**Nit: the fallback branch has no test.** At `src/input.rs:284-288`, every new test feeds the whole input in one read, so `fill_buf` already returns more than the first line. Delete lines 284-288 and every test still passes. In production this branch does run: piped stdin can arrive in pieces, for example when a producer writes `ab`, then `c\0...\n`. In that case `fill_buf` returns only `ab`, and without the fallback the result would be UTF-8, where base said BINARY. One unit test with a `Read` that returns 2 bytes per call would pin the case.

**Nit: the comment names the wrong trigger.** `src/input.rs:282` says "A custom BufRead implementation may expose less than 1024 bytes at a time." Every caller passes a std `BufReader`, so in practice the trigger is a short `read()` from a pipe or a terminal. Something like "a pipe may deliver fewer bytes than the first line in one read; fall back to the first line then" would tell the next reader why the branch exists.

Lean: -3 lines possible. Lines 284-288 clear `inspection_prefix` and copy `first_line` into it. Instead, pick whichever buffer is longer as a slice and pass it straight to `inspect_content_type`:

```rust
let sample = if first_line.len() > inspection_prefix.len() { &first_line } else { &inspection_prefix };
inspect_content_type(&sample[..sample.len().min(CONTENT_INSPECTION_LIMIT)])
```

### Teaching note

This review leaned on lens 3, which asks what proves the change right. The tests here compare against literal expected outputs, which is the right oracle for a boundary like 1024. The gap is the branch that only runs when a read comes back short, and nothing in the suite produces a short read. The same pattern shows up elsewhere in this file: `read_line_unbuffered` (`src/input.rs:327`) also behaves differently depending on how much `fill_buf` returns, so it has the same need for a reader that delivers bytes in small pieces.

**To check yourself**

Background: a `BufReader` returns whatever one `read()` gave it, so a pipe can hand over fewer bytes than the writer will eventually send. The fallback at `src/input.rs:285` compares `first_line.len()` (capped at 1024) against `inspection_prefix.len()`. Trace the stream `ab`, then `\n\0` arriving in a second read, through `try_new` at HEAD.

What content type does HEAD report for that stream, and does base report the same thing?

Hint: work out what `read_until` has collected by the time it finds `\n`, then compare that against what `fill_buf` saw.
