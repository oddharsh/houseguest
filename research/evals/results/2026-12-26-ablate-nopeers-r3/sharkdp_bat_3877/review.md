I've finished reading the diff, `src/input.rs` and the tests. I couldn't run any commands because Bash was denied, so the findings below come from reading the code.

Important: 1, Nit: 2, Pre-existing: 0

### Important

**Drafting-tool output pasted into the PR body**
- `pr-body.md`, the section `## AI policy sweep`. It contains text the contributor's tooling wrote for the contributor, not for maintainers. It quotes:
  - a keith-hall comment from #3576, cut off mid-sentence ("…a simple test case like Copilot suggested at https://github.com/sharkdp/bat/pu");
  - an instruction to the drafter: "**AI POLICY: NO WRITTEN RULE, BUT MAINTAINERS HAVE COMMENTED ON AI USE.** Read the comments above: one that pushes back is the policy in practice, and the strictest is binding."
  - a list of files it checked, some from other repos (`eth-p/bat-extras/doc/batgrep.md`, `tinted-theming/home/styling.md`).

  A bat maintainer would see a half-quoted comment from their own collaborator and an instruction that isn't addressed to them. They would ask for it to be removed, and would likely read the rest of the body with more suspicion. The whole section should go. None of bat's policy files ask for an AI disclosure (`CONTRIBUTING.md` has no AI rule).

  Basis: read

### Nits

**The comment misstates when the fallback branch runs**
- `src/input.rs:282-283` says: "A custom BufRead implementation may expose less than 1024 bytes at a time." The branch below it (`:284-288`) also runs for the normal stdin path. `InputKind::StdIn` hands its reader straight to `try_new` (`src/input.rs:212`), and `CustomReader` and files are wrapped in a plain `BufReader` (`:241`, `:248`). A `BufReader` over a pipe can return a short chunk from `fill_buf`, for example `printf 'abc' ; sleep 1; printf 'def\n…'` piped to bat. The prefix is then shorter than the first line and the old first-line behavior comes back. The code is correct; only the comment is wrong. Suggested wording: "the first read may return fewer bytes than the first line (e.g. a pipe)".

  Basis: argued. I inferred that std's `BufReader::fill_buf` returns only what one `read()` call delivered, from how std behaves; I didn't open its source.

**The integration test may duplicate the unit test**
- `tests/integration_tests.rs:2267-2285` checks the same fact as `binary_detection_scans_beyond_first_line_and_preserves_input` (`src/input.rs:434`): a NUL after the first newline makes the input BINARY. It does follow the `header_binary` pattern just above it (`:2253`). The only extra coverage is that the CLI renders `<BINARY>`, and `header_binary` already covers that. A maintainer could fairly keep it as the issue's regression test.

  Basis: read

### Notes (not findings)
- The core change looks correct to me. `fill_buf` doesn't consume input, so `first_line` and the bytes after it are still read in order; the replay assertion at `src/input.rs:445` checks this. BOM and ZIP detection still run on a prefix that starts at byte 0. The `!inspection_prefix.is_empty()` guard (`:278`) is needed: without it, empty input would make `read_until` call `fill_buf` again, which means a second `read()` at EOF (for example, a terminal waiting for a second Ctrl-D). The `OneRead` test covers that case.
- The CHANGELOG entry follows the `CONTRIBUTING.md:39-43` format, cites the PR number #3877, and sits in Bugfixes.
- I couldn't check the body's "455 passed, 5 ignored" claim because I wasn't able to run commands.

Once the AI-policy section is out of the body, I would merge.

Lean: -19 lines possible (the integration test, if the maintainer counts it as duplicate coverage)
