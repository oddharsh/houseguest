Important: 0, Nit: 2, Pre-existing: 1
No blocking issues

The fix is right. The raw scan for `-n` and `-b` used to compare the *first* `n`/`b` with the *first* `p`. Clap's `overrides_with` lets the last flag win, so for `-npn` the scan said "not numbered" while clap said "numbered". Changing to `rposition` (`src/bin/bat/app.rs:92-93`, `:118-119`) makes the scan agree with clap. Three of the four new cases fail on base:

- `-npn`: base finds n=0, p=1, so it takes the loop-through path and prints no numbers.
- `-pbp`: base finds b=1, p=0, so `number_nonblank_from_cli` is set and lines get numbered.
- `-bpb`: base finds b=0, p=1, so it takes the loop-through path and prints plain text.

The changelog entry follows the format in `CONTRIBUTING.md` ("Short description…, see #123 (@user)"). I'd merge it after the nits, or without them.

### Nits

1. **The `-pnp` case can't catch a regression** (`tests/integration_tests.rs`, second block of `repeated_combined_flags_use_last_number_or_plain_flag`). The body admits it already prints plain on base: "`-pnp` already produces plain output through clap's option handling". On base the scan picks the non-loop-through printer, but with `--decorations=auto` and no tty the output is the same. The assertion passes with or without the fix. Either drop the case or say in a comment that it only guards the clap side.

2. **Four cases are folded into one test function.** The neighbouring tests use one `#[test]` per argument combination (`numbers_honored_from_cli_when_preceeded_by_plain_in_loop_through_mode` just above, and others). With everything in one function, a failure in `-pbp` hides whether `-bpb` also broke. Splitting them makes failures easier to read. Merge either way.

### Pre-existing

- **The combined-flag scan reads the values of value-taking short options as flags** (`src/bin/bat/app.rs:90-101`, `:116-125`; the diff only changes the `position` calls inside these blocks). `-l` takes a value (`clap_app.rs:112-114`). So `bat -lbash script.sh | cat` matches `b` in the `-lbash` argument and sets `number_nonblank_from_cli`. That turns on `number_nonblank` (`app.rs:527-528`) and forces `LineNumbers` (`app.rs:648`), so piped output gets line numbers nobody asked for. `-ljson` likewise sets `number_from_cli` and turns off loop-through. Every combined-flag case already in the tests (`-pn`, `-np`, `-An`) is flags-only, so none of them hits this. It's out of scope for this PR, but worth an issue.
