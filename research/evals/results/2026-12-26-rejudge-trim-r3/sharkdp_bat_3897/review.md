No blocking issues. I'd merge this.

Important: 0, Nit: 1, Pre-existing: 1
No blocking issues

I checked the diff against `src/bin/bat/app.rs`, how `number_from_cli` and `number_nonblank_from_cli` are used (lines 485–486, 528, 648), the tests, `CONTRIBUTING.md`, the changelog, and the AI policy sweep.

- **The fix is correct.** Using `rposition` for `n`, `b` and `p` makes "the last occurrence wins," which matches how clap reads the same arguments.
  - `-npn`: before the change, the first `n` (0) was compared with `p` (1), so the flag was false and piped output dropped the numbers. Now 2 > 1, so it's true.
  - `-pbp`: before, `b` (1) > `p` (0) wrongly forced `number_nonblank`. Now 1 < 2, so the output is plain.
  - The tests for `-npn` and `-pbp` fail on the base and pass with the PR, so they cover the regression.
- **The two scanners stay in step.** The `-n` and `-b` scans are the only peers, and the diff changes both the same way.
- **The body's claims hold.** Old `-pnp` set `number_from_cli` (1 > 0), which only flips `loop_through` at `app.rs:485`. The output was already plain; only the internal path was wrong, as the body says.
- **The changelog entry** follows the `CONTRIBUTING.md` format (`see #3897 (@user)`) and sits under Bugfixes.
- **AI policy:** there's no written rule. The one maintainer comment (#3576) is neutral, so nothing applies here.

### Nits
- **The `-pnp` test can't fail** (`tests/integration_tests.rs:67-75`). As the body says, plain output was already produced on the base, so this case passes before and after the fix. It doesn't hurt, but it doesn't guard the change. Checking that `-pnp` takes the loop-through path isn't possible from stdout alone. Either note that it's there for symmetry or drop it.

### Pre-existing
- **The scanner reads the values of short options that take one** (`src/bin/bat/app.rs:90-101`, `116-124`). The combined-flag scan treats every character after `-` as a flag. So for `bat -lnginx file | cat`, the scan sees `n` in `lnginx` with no `p`, sets `number_from_cli`, and takes the non-loop-through path even though `-n` was never given. A separate argument like `-r` with a value doesn't count, since only the argument that starts with `-` is scanned. This PR doesn't make it worse: `rposition` gives the same answer for these inputs.

No lean findings: the change is four one-word swaps plus comments.
