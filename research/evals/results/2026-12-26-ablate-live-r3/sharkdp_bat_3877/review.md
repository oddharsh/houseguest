I've finished reading the diff and its call sites, so here's the review. I wasn't allowed to run `cargo test`, so every finding below rests on reading the code.

Important: 0, Nit: 2, Pre-existing: 0
No blocking issues

**What I checked**

- **Input is preserved.** `fill_buf()` at `src/input.rs:273` doesn't consume anything. `read_until` at `:279` then reads the first line from that same buffer, and `read_line` at `:307-308` returns `first_line` before reading on from the inner reader. So bytes and line boundaries are unchanged, as the body claims.
- **No extra blocking read.** For text input, `fill_buf` does the one `read()` that `read_until` used to do. For empty input, the `!inspection_prefix.is_empty()` guard at `:278` skips a second `read()` after EOF, which matters when stdin is a terminal. That guard is needed code, not padding.
- **UTF-16 and ZIP detection are unchanged.** BOM detection and `has_zip_signature` (`:350`, `:357-361`) only look at the start of the input, and the inspected sample still starts at byte 0. After detection, `read_utf16_line` still extends `first_line` from the reader.
- **The fallback block (`:284-288`) is reachable in practice.** A pipe on stdin can return a short first `read()` that's smaller than a long first line. In that case the code goes back to inspecting `first_line`, so detection is never worse than before.
- **Other code that reads this state.** `controller.rs:222,226` and `assets.rs:366` use `first_line`, which the PR doesn't change. `printer.rs:497,515` uses `content_type`, and the only change there is the intended one: a NUL byte after the first line but within the first 1024 bytes now gives `<BINARY>`.
- **CHANGELOG.** The entry is under Bugfixes and follows CONTRIBUTING.md's `see #N (@user)` format, with an extra "Closes #3554".
- **AI policy.** The repo has no written rule. The one maintainer comment in `policy.md` (keith-hall on #3576) agrees with what Copilot suggested, so nothing in it blocks this PR.

**Nits**

1. **The comment at `src/input.rs:282-283` gives too narrow a reason for the fallback.** It says the fallback exists because "A custom BufRead implementation may expose less than 1024 bytes at a time." But every production caller wraps the input in a std `BufReader` (`:241`, `:248`). The real trigger is a short first `read()` from the underlying source, such as a pipe that delivers its first chunk before the rest. A maintainer reading that comment might decide the block is dead code and delete it. Suggested wording: "the first read may return fewer bytes than the first line (e.g. a pipe)". Basis: read

2. **The parameter `first_line` in `inspect_content_type` (`src/input.rs:344`) no longer matches what it receives.** It now gets the inspection prefix, which can span several lines. Renaming it to `bytes`, as `has_zip_signature` at `:357` already does, keeps the code honest. Basis: read

**Limitation the body doesn't state**

Not a blocker, but worth one sentence in the body. For piped stdin, detection only covers whatever the first `read()` returned. If that first chunk ends with a newline and the NUL arrives in a later chunk, the input is still classified as UTF-8. Regular files are fully covered, because `BufReader`'s 8 KiB buffer gets filled by a single file read. The body's "already-buffered bytes" hints at this but never says when it matters. Basis: argued (the step I inferred is that pipe reads return chunk by chunk, as they do on Unix)

I would merge this, ideally after the comment fix.
