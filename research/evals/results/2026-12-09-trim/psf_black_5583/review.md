Important: 1, Nit: 2, Pre-existing: 0

Task: review psf/black PR "Fix crash on bytes literals containing \u, \U or \N{...}". Done: read the diff, body, policy sweep, `strings.py`, the test case, and the style doc. Next: nothing; the review is below.

## Important

**The body's repro is the wrong code, so it shows a different error from the one it claims**

- `pr-body.md:8`: `x = b'{"name": "é"}'` can't be a bytes literal, because Python rejects non-ASCII characters in `b''` ("bytes can only contain ASCII literal characters"). `black example.py` on that file reports "Cannot parse", not the `INTERNAL ERROR ... not equivalent to the source` shown on line 14.
- `pr-body.md:16`: the `--fast` output prints the same `é`, so the "silently changes the values" claim has nothing visible to show. The source probably said `b'{"name": "\u00E9"}'` and the escape got rendered somewhere between the run and the draft. The `--fast` line should then read `\u00e9`.
- This matters more than usual in this repo. cobaltt7 has closed AI-written PRs (#5370, #5372, #5151), and #5407 adds "we do expect you to look over what the AI did." A repro that can't produce its own pasted output is the first thing a maintainer would catch. Fix: paste the real escaped source and the real `--fast` output, and rerun both commands so the console block is copied verbatim.

## Nits

- `CHANGES.md:28`: the entry says "Fix crash," but under `--fast` the old code changed the bytes value without any error (body lines 15 to 17). "Fix crash, or silent change of value with `--fast`, on bytes literals containing ..." names the worse half. A maintainer would merge without it.
- `pr-body.md:31`: "The full test suite and the pre-commit hooks pass locally" is a bare claim with no output. A folded block with the `tox`/`pytest` summary line, or dropping the sentence, would fit what the template's checklist already covers.

## Code

The code change looks right to me. `strings.py:344` runs after the odd-backslash check on line 341, so `b"\\uABCD"` keeps its existing early return. Bytes still get `\x` lowercased, which preserves the value. The f-string path at `strings.py:410` relies on the default `is_bytes=False`, which holds because Python has no bytes f-strings. The test pairs a bytes literal that must stay untouched (`b"\uFaCe ..."`) with one that still changes (`B"\xA3\N{ox}"` to `b"\xa3\N{ox}"`), and covers the uppercase `B` prefix. The style doc at `current_style.md:254` only talks about strings, so it doesn't need an edit. Once the body's repro is fixed, I would merge.

## Teaching note

The lens is **verification costs more than authoring** (Ron Minsky on Signals and Threads). The code here has a strong oracle: Black's own AST equivalence check is what raised the original INTERNAL ERROR. The body has no oracle, so nothing caught the pasted repro being wrong. The same shape shows up anywhere a PR body pastes console output by hand. The fix is the same each time: copy the output from a real run, never retype it.

**Background.** A *test oracle* is whatever tells you the output is right without trusting the code that produced it. Black's oracle is `assert_equivalent` in `src/black/__init__.py`: it parses the source and the formatted result and compares their ASTs. For a bytes literal, the AST holds the decoded bytes value. Changing `\uFaCe` to `\uface` inside `b"..."` therefore shows up as a different constant, because in bytes those are 6 literal characters, not one code point.

**Where to look.** Take `strings.py:341` to `346` and feed it `b"\\\N{ox}"`: 3 backslashes, then `N{ox}`. Count what the regex puts in `backslashes`, then check which `return` fires.

To check yourself: in that input, does the new `is_bytes` branch on line 344 ever run, and would the output differ if the bytes check sat above line 341 instead of below it?

Hint: work out the parity of the backslash count first, and remember that line 341 returns early on an even count.
