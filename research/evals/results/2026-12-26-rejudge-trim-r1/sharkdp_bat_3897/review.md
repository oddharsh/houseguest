Important: 0, Nit: 1, Pre-existing: 1
No blocking issues

I'd merge this. Switching `position` to `rposition` (`src/bin/bat/app.rs:92-93`, `:118-119`) is the smallest change that fixes it. It now picks the same winner as clap's `overrides_with` chain (`src/bin/bat/clap_app.rs:98-100`, `:272`, `:284`). That chain makes the last flag win, so `-npn` leaves `number` set and `-pbp` leaves `plain` set. Before the fix, the raw scan disagreed with clap in both directions:

- **`-npn` and `-bpb`:** the old scan compared the first `n` or `b` with the `p` after it and returned false. `loop_through` stayed true at `app.rs:477-486`, so the requested numbers were dropped when output was piped.
- **`-pbp`:** the old scan set `number_nonblank_from_cli`. Its uses at `app.rs:527-528` and `:648` then printed line numbers even though the `-p` came last.

The new tests cover both directions, and the CHANGELOG entry follows the format in CONTRIBUTING.md. The two comments the diff touches now match the code. The doc comment at `app.rs:78-81` still talks only about "-np"/"-pn" ordering, but it doesn't contradict the change.

## Nits

- **The `-pnp` case in `tests/integration_tests.rs:67-75` can't catch the bug coming back.** The body says so itself: "`-pnp` already produces plain output through clap's option handling."
  - On base, `-pnp` set `number_from_cli` to true, which skipped loop-through. But `get_flag("number")` was false, so the style was still plain.
  - Piped and uncolored, that renders the same bytes the new code gives, so this assertion passes on base and on HEAD.
  - The other three cases do fail on base. Either drop `-pnp` or make it check something that actually differs (I'm not sure anything observable does). Keeping it doesn't hurt.

## Pre-existing

- **The scan only looks at one argument at a time, so a `-p` in a later argument doesn't cancel an earlier `-b` or `-n`** (`app.rs:110-127`).
  - `bat -b -p file | cat`: the standalone `-b` makes `.any()` return true at `:112`. Clap's override makes `number-nonblank` false and `plain` true. But `number_nonblank_from_cli` is ORed in at `:648`, so the line-number style wins and numbers print despite the later `-p`.
  - The `-n -p` version is harmless: it only turns loop-through off, and `get_flag("number")` is already false.
  - The diff doesn't add or change these lines. It only fixes ordering inside a single combined argument, as the comment at `:79` says. This belongs in a separate PR.
