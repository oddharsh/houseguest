I'd ask for one change to the PR description before merging. The code itself looks correct.

Important: 1, Nit: 1, Pre-existing: 0

### Important

**1. The PR description contains a leftover tooling section that a maintainer would ask to have removed** (`pr-body.md`, "## AI policy sweep" through the end of the file)

The description ends with a section that is clearly internal tooling output, not something written for the maintainer:
- the heading "### Maintainer comments on AI or LLM use in earlier issues and PRs";
- a quote from keith-hall on #3576 about Copilot and case-insensitive filename mapping, which has nothing to do with this change;
- the all-caps line "**AI POLICY: NO WRITTEN RULE, BUT MAINTAINERS HAVE COMMENTED ON AI USE.** Read the comments above: one that pushes back is the policy in practice, and the strictest is binding";
- a "Sources checked" list that includes other projects' files (`eth-p/bat-extras/doc/batgrep.md`, `tinted-theming/home/styling.md`).

That text is written to the contributor's own agent. Posted publicly, it quotes a maintainer out of context and makes the PR look like unreviewed bot output. A bat maintainer would ask for it to be deleted before engaging with the rest. The fix is to remove everything from "## AI policy sweep" to the end, and say plainly whether AI was used, if the contributor wants to.

Basis: read (`pr-body.md`, final section).

### Nit

**Detection on stdin now depends on how much data the first pipe read returns, and the description doesn't mention it** (`src/input.rs:272-288`)

For stdin, `try_new` gets a `StdinLock` (`src/input.rs:212`). On a pipe, its `fill_buf()` returns whatever the first `read` delivered. So the inspected sample is that first chunk, or the first line if the line is longer.

Concrete case: the same bytes `a\nb\0…` are reported as BINARY when read from a file. They can still be shown as text when they arrive through a pipe as two chunks, e.g. `(printf 'a\n'; sleep 1; printf 'b\0') | bat`, because the first chunk is only `a\n`.

This is no worse than before, since base only ever looked at the first line, so I wouldn't hold the merge for it. But the description says streaming behavior is preserved without stating this limit. One sentence there would cover it.

Basis: argued. I'm inferring that a pipe hands `StdinLock::fill_buf` a short first chunk from ordinary pipe behavior; I didn't run it.

### Notes, not findings
- **The logic holds up.**
  - `fill_buf` doesn't consume anything, and `read_until` then replays the same buffered bytes, so the input is unchanged.
  - The `is_empty` guard avoids a second read at EOF.
  - Falling back to the first line when it's longer than the buffered prefix (lines 284-288) prevents a regression for readers that buffer less than 1024 bytes.
  - BOM-based UTF-16 detection and the ZIP signature check still run on the new prefix.
- **The tests fit the repo.**
  - The integration test is the one CONTRIBUTING.md asks for: it's in `tests/integration_tests.rs` and mirrors `header_binary`.
  - The unit tests check that the bytes are replayed unchanged and that the 1024-byte limit holds.
- The CHANGELOG entry follows the "see #PR (@user)" format.
- I couldn't confirm the "455 passed" test count, because commands weren't available in this session. I only read the code.

Once the AI policy section is removed from the description, I would merge.
