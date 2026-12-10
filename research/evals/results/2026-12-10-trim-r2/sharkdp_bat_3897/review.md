Important: 0, Nit: 1, Pre-existing: 1
No blocking issues

The fix is right. The raw scans in `src/bin/bat/app.rs:92-93` and `:118-119` now compare the last `n`/`b` with the last `p`. That matches clap's "last one wins" handling for `plain`, which is set to override `number` and `number-nonblank` (`src/bin/bat/clap_app.rs:98-100`). I traced each new test case against the base code:

- **`-npn`:** On base, the scan compares the first `n` (index 0) with `p` (index 1) and gets false, so loop-through is used. Clap still sets `number`, but the numbers are dropped. The new test catches this.
- **`-bpb`:** Same pattern as `-npn`. On base, the `-b` numbering is lost when output is piped. The new test catches this.
- **`-pbp`:** On base, `b` (index 1) comes after the first `p` (index 0), so `number_nonblank_from_cli` is set. `app.rs:648` then forces `LineNumbers` even though clap resolved to plain. Base prints numbers, so the test catches this.
- **`-pnp`:** See the Nit below.

The comments next to the changed lines are updated and still accurate. The CHANGELOG entry follows the `see #N (@user)` format. I found no AI-policy issue. No other code reads raw args this way (the only other scan is the `--help` check at `app.rs:132`).

## Nit

- **`tests/integration_tests.rs:225-233`: the `-pnp` case passes on base too, so it doesn't test the fix.** On base, `number_from_cli` comes out true, which turns off loop-through (`app.rs:477-486`). But clap resolves the style to plain, so the full printer prints exactly `line 1\n…line 10\n` for `multiline.txt` (no tabs, no color when piped). The body admits this ("`-pnp` already produces plain output"). Still, the test sits under a name that suggests it guards the regression, and it doesn't. Either drop that case or say in a comment that it only checks output, not which printer runs.

## Pre-existing

- **`app.rs:82-127`: the scan only looks inside one argument at a time.** Because it uses `any()`, passing `-n -p` as separate arguments still sets `number_from_cli`, even though clap resolves to plain. The diff doesn't touch this or make it worse.

I would merge.
