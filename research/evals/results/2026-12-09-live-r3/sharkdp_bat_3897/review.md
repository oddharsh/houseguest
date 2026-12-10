Important: 0, Nit: 1, Pre-existing: 1
No blocking issues

The fix changes `position` to `rposition` in both raw scans (`src/bin/bat/app.rs:92-93` and `:118-119`). It's small, it fits the comment that already explains the scan, and it adds the CHANGELOG entry that `CONTRIBUTING.md` asks for ("Please update the changelog if your contribution contains changes regarding … the behavior of `bat`"). bat has no written AI policy, and nothing in the PR text breaks a rule I could quote.

I checked each new test case against the base code:
- **`-npn`:** at base the scan finds `n` at 0 and `p` at 1, so `number_from_cli` is false. The printer then loops the file straight through with no numbers, so the test fails at base. Good.
- **`-pbp`:** at base the scan finds `b` at 1 and `p` at 0, so `number_nonblank_from_cli` is true. Line 648 then adds line numbers even though clap's `-p` won. The test fails at base. Good.
- **`-bpb`:** at base the scan finds `b` at 0 and `p` at 1, so the flag is false and the output has no numbers. The test fails at base. Good.
- **`-pnp`:** at base this already prints plain output. This case is the nit below.

**Nit**

- `tests/integration_tests.rs:67-75`: the `-pnp` case also passes on base, so it wouldn't catch a regression. The body says this ("already produces plain output"), but then claims "the raw scan still selects the wrong internal printing path". Nothing tests that claim, because both paths print the same bytes for `multiline.txt`. Either delete the block (−9 lines) or drop the "wrong internal printing path" sentence from the body.

**Pre-existing**

- `src/bin/bat/app.rs:82-127`: both scans use `any()` and check each argument separately, so "last flag wins" only holds inside one combined argument. Example: `bat -b -p empty_lines.txt | cat`. The `"-b"` argument makes `number_nonblank_from_cli` true. clap lets `-p` override `number-nonblank`, but line 528 and line 648 still turn numbering on, so the output is numbered even though `-p` came last. The same applies to `-n -p` when choosing the printing path. The PR doesn't make this worse, and the title says "combined short arguments", so it belongs in a separate PR.

I'd merge this PR.
