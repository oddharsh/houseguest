Important: 1, Nit: 2, Pre-existing: 0

The code change is sound and small. I'd merge it once the body is cleaned up.

### Important

**The drafted body includes the contributor tooling's internal output**

- `pr-body.md` ends with a `## AI policy sweep` section. It contains:
  - A truncated quote of keith-hall's comment from #3576 ("Yep, looks like Copilot is correct about the case-insensitivity…").
  - A bolded block, `**AI POLICY: NO WRITTEN RULE, BUT MAINTAINERS HAVE COMMENTED ON AI USE.** Read the comments above: one that pushes back is the policy in practice, and the strictest is binding.`
  - A list of "Sources checked", including files from other repos (`eth-p/bat-extras/doc/batgrep.md`, `tinted-theming/home/styling.md`).
- This is the contributor's own checklist, not PR content. It quotes a bat collaborator out of context on an unrelated PR, and it tells the reader what to do.
- Posted as written, it would confuse the maintainers. They would ask for the body to be rewritten before reading the change.
- Fix: delete the whole section. Nothing in bat's `CONTRIBUTING.md` asks for it.
- Basis: read

### Nits

**1. The code comment and the body misstate when the fallback runs** (`src/input.rs:282-283`)

- The comment says: "A custom BufRead implementation may expose less than 1024 bytes at a time."
- The more common case is stdin, a pipe, or a lessopen preprocessor (`src/input.rs:212`, `src/lessopen.rs:205`). For these, `fill_buf()` returns only what the first `read` delivered, which can be a few bytes.
- Example: `(printf 'hdr\n'; sleep 1; printf 'x\0y') | bat`.
  - `fill_buf()` gets only `hdr\n`.
  - `read_until` stops at that newline.
  - So the inspected sample is 4 bytes, the result is `UTF_8`, and the binary bytes go to the terminal just as before.
- The fix therefore only covers input whose first read delivers the NUL. That's true for regular files and usually for `cat file | bat`, but not guaranteed for streamed input.
- The body's "inspect up to the first 1024 already-buffered bytes" hints at this but never says stdin may still miss it. Under the lean rules, a known limit like this belongs in the body as one sentence.
- Fix: say "a reader (e.g. a pipe) may expose fewer than 1024 bytes" in the comment, and add one sentence about the streaming limit to the body.
- Basis: read for the code path (`src/input.rs:272-288`). Argued for the pipe chunking, which depends on OS pipe scheduling and wasn't run.

**2. The body's Validation section lists only command lines**

- It doesn't show the new tests failing on `base`.
- `header_binary_with_null_after_first_line` is the regression test for #3554. Showing it fails before the fix and passes after would make the claim easy to check.
- Basis: read (`pr-body.md`)

### Checked and fine

- **The empty-input guard (`if !inspection_prefix.is_empty()`, line 278) is needed.** `BufReader::fill_buf` returns empty after `read` returns 0, and a following `read_until` would call `read` again. On a tty, that would mean pressing Ctrl-D twice.
- **Using `first_line[..1024]` when the first line is longer than the prefix is correct.** Both start at the same offset, so the longer one contains the shorter.
- **BOM, UTF-16 and ZIP detection are unchanged.** `inspect_content_type` and `has_zip_signature` only look at the start of the buffer, which is the same bytes as before.
- **The CHANGELOG entry matches the house format** ("Closes #N, see #PR (@user)", as on lines 12, 15 and 19).
