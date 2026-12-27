Important: 0, Nit: 1, Pre-existing: 1
No blocking issues

The fix is correct. `src/bin/bat/clap_app.rs:97-100` makes `plain` override both `number` and `number-nonblank`, so the last flag wins. Before this PR, the raw scan at `src/bin/bat/app.rs:92-93,118-119` compared the *first* `n`/`b` against the *first* `p`, which disagrees with clap whenever a letter repeats:

- **`-pbp` was really broken.** `b`=1 > `p`=0 set `number_nonblank_from_cli`, and `app.rs:648` then forced line numbers even though clap had cleared `-b`.
- **`-npn` lost its numbers.** `n`=0 < `p`=1 left `number_from_cli` false, so the loop-through printer was chosen even though clap had `-n` set.

Switching to `rposition` lines both scans up with clap. The CHANGELOG entry follows the file's format. The body's claims match the code.

## Nits

**1. The `-pnp` assertion can't catch a regression.** It's at `tests/integration_tests.rs`, the second block of `repeated_combined_flags_use_last_number_or_plain_flag`.
- On base, `-pnp` gave `n_pos`=1 > `p_pos`=0, so `number_from_cli` was true. That made `loop_through` false (`app.rs:485`), meaning bat took the decorated printing path instead of copying the file through unchanged.
- But clap's style was still plain (`app.rs:641` sees `number` as false; `:655` returns `Plain`), and test stdout isn't a terminal. So the expected output, plain lines with no colour, is very likely the same before and after the fix.
- The body says this case "still selects the wrong internal printing path", but the test can't see that path. Either say so in the body or drop the claim that this case is covered. The other three cases do fail on base.

Basis: argued. I couldn't run the test on base in this sandbox; that the decorated printer gives byte-identical output with plain style and no colour is inferred.

## Pre-existing

**1. Values attached to short options get scanned as flags.** The scan at `app.rs:116-122` (and `:90-101`) checks every character of any `-xyz` argument, including a value glued to a value-taking short option such as `-l<lang>`.
- `bat -lbash script.sh | cat` gives `chars` = `l,b,a,s,h`, so `b_pos`=1 with no `p`, and `number_nonblank_from_cli` becomes true.
- `app.rs:648` then forces `LineNumbers`, so piped output gets non-blank line numbers nobody asked for.
- Likewise, `-lpython` has its last `n` after its last `p`, so `number_from_cli` becomes true and loop-through is turned off.
- This comes from #3857's scan design and isn't changed by `position`→`rposition`: the result for these inputs is the same either way.

Basis: read for the code path (`app.rs:116-122`, `:648`). That clap accepts the attached-value form `-lbash` is assumed, not checked.

I would merge.
