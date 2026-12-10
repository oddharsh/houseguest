Important: 0, Nit: 2, Pre-existing: 1
No blocking issues

Swapping `position` for `rposition` is the right one-line fix. The comment edits are accurate and the changelog entry matches the format in `CONTRIBUTING.md` ("- Short description …, see #123 (@user)"). Three of the four new cases fail on `base`: `-npn` (base: n_pos=0 < p_pos=1, so it falls into loop-through and loses the numbers), `-pbp` and `-bpb`. Nothing in the policy sweep blocks this. I'd merge once the nits are addressed or waved off.

## Nits

1. **The `-pnp` case can't catch a regression** (`tests/integration_tests.rs:67-75`).
   - On `base`, `-pnp` already sets `number_from_cli = true` (n at 1 > p at 0). That skips loop-through, but `forced_style_components` (`src/bin/bat/app.rs:641-655`) still ends up plain, because clap's `plain.overrides_with("number")` clears `number`.
   - So the asserted stdout is the same with or without the fix. The PR body says as much ("already produces plain output").
   - Fix: drop that block, or keep it and say it's coverage, not a regression test.

2. **Four cases are packed into one test function** (`tests/integration_tests.rs:57-92`).
   - The file uses one test per flag combination, named for the behavior: `numbers_ignored_from_cli_when_followed_by_plain_in_loop_through_mode` (:193), `numbers_honored_from_cli_when_preceeded_by_plain_in_loop_through_mode` (:206), `number_nonblank_ignored_when_followed_by_plain` (:296).
   - With everything in one function, a failure on `-bpb` stops the test before the later cases run, and the failing test's name doesn't say which flag broke.
   - Fix: split it into named tests that match the neighbours.

## Pre-existing

1. **"Last flag wins" still doesn't hold across separate arguments.**
   - The scan at `src/bin/bat/app.rs:110-127` uses `any()` on each argument on its own. So `bat -b -p empty_lines.txt` sets `number_nonblank_from_cli = true` from the standalone `-b`, even though clap lets the later `-p` override `number-nonblank` (`clap_app.rs:97-100`).
   - `app.rs:648` then ORs in `number_nonblank_from_cli` and forces `LineNumbers`, so the output is numbered when it should be plain.
   - This is the same class of bug the PR fixes inside one combined argument, and the body says "`-pbp` should use plain output" without noting that `-b -p` still doesn't.
   - This code predates `base`, so it's not for this PR. A follow-up could also mention it in the body.

Lean: -9 lines possible (the `-pnp` block).
