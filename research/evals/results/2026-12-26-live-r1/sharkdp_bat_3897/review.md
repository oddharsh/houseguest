Important: 0, Nit: 2, Pre-existing: 0
No blocking issues

I'd merge this. The fix replaces `position` with `rposition` in both raw scans (`src/bin/bat/app.rs:92-93` and `:118-119`) and nothing else. The comments around those lines are updated to match, and it adds a CHANGELOG entry under Bugfixes as `CONTRIBUTING.md` asks ("Please update the changelog if your contribution contains changes regarding … the behavior of `bat`"). bat has no written AI policy, and the PR doesn't conflict with the one maintainer comment on AI use. I checked the claims in the body against the code:

- **Base, `-npn`:** the scan compares n@0 with p@1, so `number_from_cli` is false and the loop-through printer is used. The numbers are lost. The new test catches this.
- **Base, `-pbp`:** the scan compares b@1 with p@0, so `number_nonblank_from_cli` is true. `forced_style_components` (`app.rs:648`) then checks it before plain and returns `LineNumbers`, so numbers appear. The new test catches this.
- **Base, `-bpb`:** b@0 vs p@1 gives false. clap's own `number-nonblank` flag may still be set if `-b` overrides `-p` in clap, but `loop_through` (`app.rs:477-486`) only looks at `number_*_from_cli`, so the output goes through loop-through without numbers. The new test catches this.

**Nit 1: the `-pnp` case doesn't test the fix, but the body says it does.** The body says it adds "regression coverage for all four combinations". On base, `-pnp` gives n@1 > p@0, so `number_from_cli` is true and `loop_through` is false. But clap resolves to plain (the body says so itself), `forced_style_components` returns `Plain`, and stdout is the same plain text either way. So the assertion at `tests/integration_tests.rs:67-75` passes with or without the change. Either say in the body that `-pnp` only checks that output stays the same, or drop that block (−9 lines).

**Nit 2: four cases in one test, where the file uses one test per case.** `tests/integration_tests.rs:217` puts four unrelated cases in one test. The neighbouring tests give each combination its own named test: `numbers_ignored_from_cli_when_followed_by_plain_in_loop_through_mode` (:193), `numbers_honored_from_cli_when_preceeded_by_plain_in_loop_through_mode` (:206), `number_nonblank_ignored_when_followed_by_plain` (:296). As written, a failure in the `-pbp` case hides whether `-bpb` also broke. Splitting into three tests (`-npn`, `-pbp`, `-bpb`) would match the file.

Lean: -9 lines possible (the `-pnp` block, if it isn't meant as an unchanged-output check).
