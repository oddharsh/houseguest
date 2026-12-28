Important: 0, Nit: 1, Pre-existing: 1
No blocking issues

I couldn't run anything because Bash is denied in this session. So I didn't run `cargo test`, and every basis below is `read`.

**What the change does.** It replaces `position` with `rposition` in the two raw argument scanners (`src/bin/bat/app.rs:92-93` and `:118-119`). After the change, the scanners agree with clap's last-one-wins rule: `-p` is declared with `.overrides_with("number")` and `.overrides_with("number-nonblank")` at `src/bin/bat/clap_app.rs:97-100`. I traced each combination by hand:
- **`-npn`:** before, the first `n` (index 0) came before `p` (index 1), so `number_from_cli` was false. The loop-through path dropped the line numbers that clap had kept. After, `n` is at index 2 and comes after `p`, so the scanner returns true.
- **`-pbp`:** before, `number_nonblank_from_cli` was true. It feeds straight into `number_nonblank` at `app.rs:527-528` and into the style choice at `app.rs:648`, so `-pbp` showed numbers even though `-p` came last. After, it's false. This is the user-visible fix the body describes.
- **`-bpb`:** both the old and new code return true here, so the output doesn't change. The test pins it down.

The comments above the scanners (`app.rs:78-81`, `:109`) still describe the code correctly. The changelog entry follows the format in `CONTRIBUTING.md:39-44` and sits under Bugfixes. Regression tests were added, which `CONTRIBUTING.md:78` asks for. There's no written AI policy, and nothing in the PR runs against the one maintainer comment on AI use.

## Nits

**The `-pnp` assertion passes with or without the fix** (`tests/integration_tests.rs`, second block of `repeated_combined_flags_use_last_number_or_plain_flag`). Before the fix, `-pnp` set `number_from_cli` to true. That flag only affects the loop-through decision (`app.rs:485`); unlike the nonblank flag at `app.rs:648`, it doesn't change the style. Clap's `-p` override already gives plain style, so the non-loop-through printer prints the same plain text the new code prints. The body says this itself ("already produces plain output"). The case is harmless, but it isn't a regression test for this change. It could be dropped, or the body could say it's there only as coverage.
Basis: read

## Pre-existing

**Separate arguments still beat a later `-p`** (`app.rs:84`, `:112`, unchanged). The `== "-n"` / `== "-b"` checks return true no matter what comes after. So `bat -b -p` still sets `number_nonblank_from_cli` and shows numbers through `app.rs:528`/`:648`, even though clap's override means `-p` should win. This is the same last-flag-wins bug, but across separate arguments rather than inside one combined argument. The diff doesn't touch it or make it worse. It could be a follow-up.
Basis: read

I would merge this as is.
