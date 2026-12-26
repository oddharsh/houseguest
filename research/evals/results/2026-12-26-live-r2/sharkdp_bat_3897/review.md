Important: 0, Nit: 0, Pre-existing: 1
No blocking issues

I'd merge this as is. I couldn't run anything: I wasn't allowed to run `cargo test` here, so every basis below comes from reading the code.

**What I checked**

- **The fix is right.** It changes the two scans for `-n`/`-p` and `-b`/`-p` inside one combined argument from `position` to `rposition` (`src/bin/bat/app.rs:92-93` and `:118-119`). That matches how clap handles these flags: `plain` overrides `number` and `number-nonblank` (`src/bin/bat/clap_app.rs:97-100`), so the last one given wins.
- **The bug is real.** Take `-pbp` before the fix: the first `b` is at 1 and the first `p` at 0, so `number_nonblank_from_cli` came out true. That value forces line numbers through `forced_style_components` (`app.rs:648`) and turns off loop-through (`app.rs:486`), so the user asked for plain output and got numbered lines. With `rposition`, the last `b` (1) comes before the last `p` (2), and the output stays plain. `-npn` and `-bpb` follow the same logic.
- **Nothing else needs the change.** No other code in `src/` scans flags this way (I grepped `position(` and `chars().skip(1)`), and both copies of the scan were updated.
- **The tests fit.** The new test mirrors its neighbour `numbers_honored_from_cli_when_preceeded_by_plain_in_loop_through_mode` and covers all four combinations. The body is upfront that `-pnp` already printed plain and is only there as a guard.
- **House rules are met.** The changelog entry follows the format in `CONTRIBUTING.md` and points at the PR number. The rewritten comments match the new code, and the older comment at `app.rs:78-81` is still accurate.
- **Nothing to trim.** The diff only swaps four method names and updates comments.
- **AI policy.** The repo has no written rule. The only maintainer comment found (#3576) treats Copilot's suggestions as useful, and nothing in this PR runs against it.

**Pre-existing**

- **`src/bin/bat/app.rs:90-123`: the scan reads attached option values as if they were flags.** It checks every character after the `-` and never stops at a short option that takes a value. Those options are `-l` (`clap_app.rs:113`), `-m` (`:398`), `-H` (`:138`) and `-r` (`:570`).
  - Example: `bat -lbibtex file`. The argument starts with `-`, is longer than 2 characters, and contains a `b` but no `p`. So `number_nonblank_from_cli` is true (`app.rs:117-121`), and `forced_style_components` forces line numbers (`app.rs:648-651`) even though no `-b` was given.
  - `-lpython` does the same for `number_from_cli`: its `n` (5) comes after its `p` (0), so piped output stops using loop-through (`app.rs:485`).
  - The PR doesn't add this or make it worse: both arguments give the same result with `position` and `rposition`. It belongs in a separate fix.
  - Basis: read
