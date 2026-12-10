Important: 0, Nit: 2, Pre-existing: 2
No blocking issues

The fix holds up. I traced all four cases through `src/bin/bat/app.rs` on base and HEAD, and the two `rposition` swaps are the whole change it needs. The changelog entry follows the CONTRIBUTING.md format (`- Short description ..., see #123 (@user)`), and the AI policy sweep has no written rule this PR breaks. I'd merge it after the nits, or as is.

### Nits

1. **The `-pnp` assertion passes on base too, so it guards nothing.** In `tests/integration_tests.rs:67-75`, the base scan gives `n_pos=1 > p_pos=0`, so `number_from_cli` is true and `loop_through` turns false. clap still resolves `-pnp` to plain, though, so `style_components` (`app.rs:655`) returns `Plain` and stdout is the same bare lines either way. The body says as much ("already produces plain output"). Either drop the case or assert something that actually differs between the two paths. The other three cases do fail on base: `-npn` and `-bpb` go through loop-through and drop their numbers, and `-pbp` gets numbered because `number_nonblank_from_cli` feeds `app.rs:648`.

2. **The inner comment at `app.rs:94-96` now restates the edited comment at `app.rs:88-89`.** It still says "-n comes after -p" without "last." That's harmless, but the PR rewrote one copy and left the other, so the two now drift. Editing it to match, or deleting it since 88-89 already says the same thing, would cost one line.

### Pre-existing

1. **The raw scan reads the values of short options as flags.** The scanner at `app.rs:90-102` and `116-126` treats every character after `-` as a flag. `-l` (`clap_app.rs:113`), `-H`, `-m` and `-r` all take values, though. For `bat -lbash script.sh | cat`, the scan finds `b` in `bash` with no `p`, so `number_nonblank_from_cli` is true and `app.rs:648` numbers the non-blank lines. The user never passed `-b`. `-ljson` trips `number_from_cli` the same way. This came in with the scanner, and `position` and `rposition` give the same answer on these inputs, so the PR neither causes it nor makes it worse.

2. **Only orderings inside one argument are handled.** `bat -b -p file | cat` sets `number_nonblank_from_cli` from the standalone `-b`. clap lets `-p` override `number-nonblank`, but `app.rs:648` ORs in the raw flag anyway, so the output comes out numbered. The body scopes its claim to combined flags, so this belongs in a separate issue.

---

**Narrative review (lens 7).** The useful order for reading this diff is: the call sites first (`app.rs:485`, `527`, `648`), then the scan. That order shows the raw scan decides real output on two paths (loop-through and the style override), which is what makes both pre-existing findings real bugs rather than style.

The hidden structure is two parsers for one command line. clap resolves "last flag wins" through `overrides_with`, and a hand-rolled scanner re-derives a subset of the same answer. Every finding above is drift between those two copies.

**To check yourself**

Background: a *test oracle* is whatever a test compares output against, independent of the code under test. A regression test proves something only if it fails on the base commit. If base and HEAD produce the same stdout, the assertion has no oracle for the bug.

Where to look: `app.rs:648` and `app.rs:655`, plus the clap definition of `plain` at `clap_app.rs:97-101`. Trace what `bat multiline.txt -pnp --decorations=auto` prints on base.

What would you add to the `-pnp` case so it fails on base and passes on HEAD?

Hint: compare which printer runs on each commit, then think about which visible output differs between the loop-through printer and the full printer when the style is plain (tabs are one candidate; see `tab_width` at `app.rs:487-498`).
