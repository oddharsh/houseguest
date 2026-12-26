Important: 0, Nit: 2, Pre-existing: 0
No blocking issues

I would merge this. The fix is in the shared `InputReader::try_new` (`src/input.rs:267`), which every input kind goes through: stdin at `:212`, files at `:241`, custom readers at `:248` and lessopen at `src/lessopen.rs:205`.

- **No input is lost or reordered.** `fill_buf()` at `src/input.rs:273` only looks at the buffer, and `read_until` then reads those same bytes. The new unit test also reads the whole input back and checks it matches.
- **No extra read.** The `is_empty` guard at `:278` stops a second read at EOF. That matters on a terminal, where a second read would block. `input_detection_does_not_read_twice` covers this case.
- **Short buffers keep the old behavior.** When the buffered prefix is shorter than the first line, the fallback at `:284-288` inspects the first line, as before. That line always starts with the buffered bytes, so nothing is inspected less than before.
- **UTF-16 and ZIP detection are unchanged.** `inspect_content_type` (`:344-355`) still sees the same leading bytes, so the BOM and ZIP-signature checks at the start of the input behave as before.
- **Tests and changelog follow the house rules.** The integration test copies its neighbour `header_binary` (`tests/integration_tests.rs:2254`), as CONTRIBUTING.md asks. The changelog entry uses the "see #PR (@user)" format.

**Nits**

1. **The PR body contains pasted tooling output.** The "AI policy sweep" section includes a cut-off quote from keith-hall and a "Sources checked" list with unrelated repos (`eth-p/bat-extras/doc/batman.md`, `tinted-theming/home/styling.md`). It tells a maintainer nothing about the change and pings attention for no reason. It should be removed from the body. Basis: read (pr-body.md, "AI policy sweep" section)

2. **The comment at `src/input.rs:282-283` understates when the fallback runs.** It says "A custom BufRead implementation may expose less than 1024 bytes at a time." The common real case is the stock stdin at `src/input.rs:212` reading from a pipe, where the first `read` can return a short chunk before the first newline. Saying "a short first read (e.g. from a pipe)" would keep a later cleanup from deleting the fallback as if only exotic readers needed it. Basis: argued (that a pipe's first read can return fewer than 1024 bytes before a newline is OS behaviour, not something I ran here)
