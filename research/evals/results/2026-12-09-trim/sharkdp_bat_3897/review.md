Important: 0, Nit: 2, Pre-existing: 2
No blocking issues

I'd merge this. The fix swaps `position` for `rposition` in 4 lines, and that matches how clap already settles these flags. `plain` is declared with `.overrides_with("number")` and `.overrides_with("number-nonblank")` (`src/bin/bat/clap_app.rs:97-100`), so the last of `-p`, `-n`, `-b` wins. The raw scan now compares the same last positions clap compares.

I traced each test case through the base code:

- **`-npn` (fails on base).** The scan compares the first `n` (index 0) with `p` (index 1) and returns false. That leaves `loop_through` true when piped (`app.rs:477-486`), so clap's `number` flag is ignored.
- **`-bpb` (fails on base).** It fails the same way: `number_nonblank_from_cli` comes out false, so loop-through drops the numbers.
- **`-pbp` (fails on base).** `b` (index 1) comes after the first `p` (index 0), so `number_nonblank_from_cli` is true. `forced_style_components` (`app.rs:648`) then forces `LineNumbers` even though clap resolved to plain. This one is a visible bug, and the test catches it.
- **`-pnp` (probably passes on base too).** clap resolves it to plain, and the full printer and the loop-through printer likely print the same bytes for `multiline.txt`. The body says this already works, so that's fine. I didn't run anything, so treat "fails on base" above as traced by hand.

The CHANGELOG entry follows the `CONTRIBUTING.md` format, and the comments above the touched lines (`app.rs:79-81`, `109`) still describe the code correctly.

### Nits

- **`tests/integration_tests.rs:58`**: the test packs 4 cases into one function. The neighbors give each case its own test (`numbers_honored_from_cli_when_preceeded_by_plain_in_loop_through_mode` at `:213`). With one function, a failure on `-pbp` hides whether `-bpb` also broke. Splitting it into 2 tests, one per flag (`-n` and `-b`), would match the file.
- **`pr-body.md:20-23`**: `## Tests` lists 2 commands with no result. Either say they passed, or say which cases fail on base (`-npn`, `-pbp`, `-bpb`). The second option tells the reviewer more.

### Pre-existing

- **`app.rs:84` and `app.rs:112`**: the scan treats each argument on its own, so a `-p` in a later argument doesn't cancel an earlier one. With `bat -b -p file | cat`, the exact `"-b"` match sets `number_nonblank_from_cli`. clap resolves to plain, but `forced_style_components` (`app.rs:648`) still forces `LineNumbers`, so numbers get printed. This is the same kind of bug the PR fixes, only across separate arguments. The diff doesn't touch those lines and doesn't make them worse.
- **`app.rs:90-101`**: the combined-flag scan reads short options that take a value as if they were flags. `-ljson` has an `n` and no `p`, so `number_from_cli` comes out true and `loop_through` is turned off when piped. This happens with `position` and `rposition` alike.

---

**Teaching note.** The scan builds a second copy of a fact clap already decides: which of `-p`, `-n`, `-b` wins. The copy drifted from the original in 2 ways: first occurrence versus last, and one argument at a time versus across arguments. This PR fixes the first. The second is still open, and it's the `-b -p` bug above. The lens here is "one owner per fact." The scan exists because `matches` merges in the config file. A better owner would be a second clap parse of `build_args_without_config()` (`app.rs:228`), with the answer read from `get_flag("number")` on that parse. Then clap owns the precedence rule in one place.

To check yourself: an invariant is a fact that holds whenever code can observe the state. Here it would be "if clap's merged `matches` says plain won, no line numbers are printed." Trace `bat -n -p file | cat` through `app.rs:84` and then `app.rs:641-655`.

Does that command print line numbers, and which line decides it?

Hint: check which branch of `forced_style_components` reads clap's resolved value and which reads the raw scan.
