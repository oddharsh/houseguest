Important: 2, Nit: 2, Pre-existing: 0

## Important

**1. The drafted body still carries the contributor's internal tooling output.** `pr-body.md` ends with a `## AI policy sweep` section: a scraped quote from keith-hall on #3576, the all-caps verdict "AI POLICY: NO WRITTEN RULE, BUT MAINTAINERS HAVE COMMENTED ON AI USE," and a list of 13 files it checked, including some from `eth-p/bat-extras` and `tinted-theming/home`. If that posts, a maintainer reads a machine-written audit of their own comments, and that alone gets PRs closed. Delete the whole section.

**2. The short-read fallback has no test, and its comment names the wrong trigger.** The comment at `src/input.rs:282-283` says the branch only matters for "a custom BufRead implementation." Production code reaches it in 2 other ways:
- stdin, which `src/input.rs:212` passes straight in as a `StdinLock`.
- The LESSOPEN pipe at `src/lessopen.rs:205`.

On both, the first `fill_buf()` returns whatever one `read()` delivered, and a pipe can deliver less than the first line. Nothing tests the branch either: `binary_detection_scans_beyond_first_line_and_preserves_input` reads a slice that is buffered in full, and `input_detection_does_not_read_twice` uses 5-byte or empty input. Deleting lines 284-288 would break no test, even though they exist to keep the old long-first-line behavior.

The same path also leaves part of #3554 open, and the body doesn't say so. Take `gpg -d file | bat` where the first pipe read returns `packet-header\n` and the NUL arrives in the second read. `inspection_prefix` holds only those 14 bytes, so the input is still classified UTF-8. The integration test `header_binary_with_null_after_first_line` reads a file, so it never hits this.

Fix: reword the comment to name short reads on pipes and stdin. Add a unit test with a `Read` that returns `b"abcdefgh"` and then `b"ij\n"`, and assert that `first_line` and `content_type` come from the full line. Add one sentence to the body saying detection only sees bytes already buffered when bat starts reading, so piped input can still slip through.

## Nit

- In `pr-body.md`, the `## Summary` bullets narrate the diff and `## Validation` lists commands with no output. bat's merged PRs run as short prose. Keep the root-cause paragraph and the #3763 note, and fold the test count into one sentence.
- The Validation line uses an em dash ("`cargo test ...` — clean run"). It's one more machine tell in a body that already has a bigger one (finding 1).

The code itself reads well. Peeking with `fill_buf()` before `read_until` is the right order, because peeking after the first line would block on interactive stdin. The empty-input guard at line 278 avoids asking a terminal for a second EOF, and `input_detection_does_not_read_twice` pins that with `WouldBlock`. The changelog entry follows the "Closes #N, see #M (@user)" form that 6 other entries in `CHANGELOG.md` use. Once finding 1 is fixed and the fallback has a test, I would merge it.

## Teaching note

Finding 2 is lens 3: the oracle has to cover every way input reaches the guarded call. A **test oracle** is whatever tells a test the right answer without trusting the code under test. Here, the 2 unit tests only ever feed `try_new` a fully buffered slice, so they check one input shape and miss the one the guard exists for. The same shape shows up in `read_line_unbuffered` at `src/input.rs:327`: it also works off a single `fill_buf()`, so any test of it needs a reader that returns data in pieces.

**To check yourself**

Background: a pipe's `read()` returns the bytes available at that moment, which can be fewer than you asked for. `BufReader::fill_buf()` performs at most one such read, and `read_until` keeps reading until it finds the delimiter.

Where to look: `src/input.rs:272-290`. Trace a stdin pipe whose first read returns `ab` and whose second returns `cdef\n\0`.

Which bytes does `inspect_content_type` receive, and is the input classified binary?

Hint: compare `first_line.len()` with `inspection_prefix.len()` at line 285, then check which of the two buffers ever saw the NUL.
