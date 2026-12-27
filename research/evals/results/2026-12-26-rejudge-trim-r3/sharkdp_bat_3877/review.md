Important: 0, Nit: 1, Pre-existing: 0
No blocking issues

**Nits**

- **The comment at `src/input.rs:282-283` names the wrong case.** It says the first-line fallback is for "a custom BufRead implementation [that] may expose less than 1024 bytes at a time". The more common case is plain stdin. A `bat` reading from a pipe gets whatever the writer has flushed so far. For example, in `slow-producer | bat`, the first `fill_buf()` can return a short chunk that ends partway through line 1. The fallback is what keeps that from inspecting less than the old code did. Two consequences of that comment:
  - Someone who reads it as only covering custom readers might delete the branch, and long first lines read from pipes would quietly lose detection.
  - On a pipe, detection now depends on how the writer chunks its output: a short first chunk followed by a NUL later in the first 1 KB still comes out as UTF-8.

  The second point is no worse than base, so it doesn't block. It is worth one line in the comment, or in the body's Compatibility section.

**Things I checked that hold up**

- **Byte order and replay.** `fill_buf()` doesn't consume anything, so the bytes and line boundaries are unchanged. The unit test replays every line and compares it to the input, which pins this down.
- **Empty input.** The `!inspection_prefix.is_empty()` guard at `src/input.rs:278` is needed, not padding. Without it, empty input would call `fill_buf()` a second time through `read_until`, and an interactive stdin would need a second Ctrl-D. `input_detection_does_not_read_twice` covers this.
- **The 1024-byte boundary.** It is tested from both sides: a NUL at index 1023 gives BINARY, and a NUL at index 1024 gives UTF_8.
- **UTF-16 and ZIP detection.** The prefix still begins at byte 0, so BOM detection and `has_zip_signature` (`starts_with`) behave as before. The UTF-16 branch still rebuilds `first_line` from the same reader position.
- **Other callers.** `inspect_content_type` has one caller, so no other detection path is left inspecting only the first line. `get_first_line_syntax` in `src/assets.rs:361` still reads `first_line`, which is unchanged.
- **Contribution rules.** The changelog entry is under Bugfixes and uses the "Closes #…, see #PR (@user)" form that 16 other entries use. The CLI regression test in `tests/integration_tests.rs` is the kind CONTRIBUTING.md asks for. Neither CONTRIBUTING.md nor any written AI policy says anything this PR runs into.

**Lean:** none of the contributor's lines can go. The fallback block is needed for short stdin reads, and the empty-input guard prevents a regression that the change would otherwise introduce.

I would merge this, ideally with the comment fixed.
