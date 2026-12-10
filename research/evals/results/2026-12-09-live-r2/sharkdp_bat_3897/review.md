Important: 0, Nit: 1, Pre-existing: 1
No blocking issues

I'd merge this. The change swaps `position` for `rposition` in two scans and adds a changelog entry in the format CONTRIBUTING.md asks for. The comments next to the changed lines were updated to match, and the bug the body describes is real. On base, `-npn` compares the first `n` (index 0) with the first `p` (index 1), so `number_from_cli` comes out false. The output then goes through loop-through and loses its line numbers, even though clap's last-wins handling turns numbering on. The `-npn`, `-pbp` and `-bpb` assertions each fail on base, so the test does catch a regression.

The repo has no written AI policy. The one maintainer comment in policy.md (#3576) is neutral about Copilot, and nothing in the body reads as machine-written enough to flag.

**Nit**

- `tests/integration_tests.rs:67-75`: the `-pnp` assertion passes on base too. On base the scan sets `number_from_cli` to true (n at 1, p at 0), which turns loop-through off. The full printer still prints plain text, though, because `-p` wins in clap. The body says as much ("`-pnp` already produces plain output"). So this case doesn't test anything the fix changed. Either drop it, or keep it and don't count it toward "regression coverage for all four combinations."

**Pre-existing**

- `src/bin/bat/app.rs:90-101` and `116-125`: the raw scan treats every character after a single `-` as a flag, including the values of short options that take one. `bat -lnim file | cat` finds an `n` and no `p`, so `number_from_cli` is set and piped output gets line numbers nobody asked for. `-lpython` has an `n` after a `p`, so it does the same. This was true before this diff, and switching to `rposition` doesn't change it, so it belongs in its own issue.
