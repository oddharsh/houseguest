Important: 1, Nit: 1, Pre-existing: 0

I'd merge the code. The fix is right and small, but one thing in the drafted PR body has to change before it goes up.

### Important

**1. The PR body still contains the contributor's tooling output (`pr-body.md`, section "## AI policy sweep")**

The last section of the body isn't written for the maintainer. It's an internal checklist addressed to the contributor:

> **AI POLICY: NO WRITTEN RULE, BUT MAINTAINERS HAVE COMMENTED ON AI USE.** Read the comments above: one that pushes back is the policy in practice, and the strictest is binding. Sources checked: …

- It quotes a collaborator's unrelated comment from #3576.
- It lists files from other repos (`eth-p/bat-extras/doc/batgrep.md`, `tinted-theming/home/styling.md`).

None of this says anything about the change, and the maintainer would ask for it to be removed. Delete the whole section. If the contributor wants to disclose AI use, one sentence does that.

Basis: read

### Nit

**2. The body overstates the fix for streamed stdin (`src/input.rs:272-274`)**

The prefix that gets inspected is whatever `fill_buf()` returned in its first read. For a regular file, `BufReader` fills up to 8 KiB, so the fix works. For a pipe whose writer sends one line at a time (`producer | bat`), that first read often holds only the first line. In that case nothing beyond the first line is inspected and the old behavior stays.

The code comment says this ("already-buffered prefix"), but the Summary's "detect binary content beyond the first line" reads as unconditional. One sentence in the body naming this limit would set the right expectation.

Basis: argued (inferred: how pipe writers chunk their output; I didn't run it)

### What I checked and found sound

- **Empty input:** the `if !inspection_prefix.is_empty()` guard at `src/input.rs:278` is needed. Without it, `read_until` would call `fill_buf` a second time after EOF, and `input_detection_does_not_read_twice` tests exactly that.
- **Short buffers:** the fallback at `src/input.rs:284-288` inspects whichever is longer, the first line or the buffered prefix. A short buffer therefore never inspects less than before.
- **ZIP and BOM checks:** the ZIP signature check (`has_zip_signature`, `starts_with`) and BOM precedence behave the same on the longer prefix.
- **First-line syntax detection:** `get_first_line_syntax` (`src/assets.rs:366`) still receives the unchanged `first_line`.
- **Signal interruptions:** bat installs no signal handlers (no `ctrlc` or `signal-hook` in `Cargo.toml` or `src`). So the bare `fill_buf()?` can't fail on an interrupted read in a way `read_until` would have retried.
- **New integration test:** it mirrors `header_binary` at `tests/integration_tests.rs:2254`.

I couldn't run the tests in this environment, so the body's "455 passed" claim is unverified.

There are no lean findings. Each added code line is there for a reason the tests cover.
