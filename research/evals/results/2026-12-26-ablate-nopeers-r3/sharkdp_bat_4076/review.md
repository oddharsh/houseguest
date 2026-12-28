Important: 0, Nit: 1, Pre-existing: 0
No blocking issues

I'd merge this once the changelog placeholder is filled in. Shell commands were blocked here, so I couldn't build bat or run the tests. Everything below comes from reading the code.

**Why the fix holds**

The diff adds a check to the UTF-16BE branch of `InputReader::try_new`, at `src/input.rs:294-301`: `&& !(first_line.len() % 2 == 0 && first_line.ends_with(&[0x00, 0x0A]))`. I traced the cases through `read_utf16_line` (`src/input.rs:368-392`):

- **Plain first line** (`FE FF 00 68 … 00 0A`): the read at `:279` stops at the real newline, so the length is even and the line ends `00 0A`. The extra read is skipped, which is the fix.
- **`0x0A` as the low byte of another character** (U+4E0A, `4E 0A`, as in `test_UTF-16BE-complicated.txt`): the line ends `4E 0A`, so `read_utf16_line` still runs. The existing `utf16be` test (`tests/integration_tests.rs:2093`) keeps covering this.
- **`00 0A` across a character boundary** (for example U+0100 then U+0A41 gives `01 00 0A 41`): the read stops at an odd length, so the even-length check correctly keeps reading. Both parts of the condition are needed.
- **No trailing newline:** the line doesn't end `00 0A`, so `read_utf16_line` runs, gets EOF and returns. Same as before.

The even-length check assumes the line starts on an even offset. That holds because UTF-16BE is only detected from the 2-byte BOM at offset 0. `read_line` (`:320-321`) is unchanged, so lines 2 onward are handled as before.

The new test (`tests/integration_tests.rs:2105`) uses `test_UTF-16BE.txt` with `--style=numbers`. It expects `   1 hello world\n   2 this is a test\n`, the same text the existing `utf16` test at `:2077` gets under `--plain`. A merged first line would print a single line number, so the test does catch this bug. I couldn't run it to confirm the body's claim that it fails without the fix.

The body's claim that UTF-16LE is unaffected is correct: the LE branch at `:292-293` is unchanged.

**Policy:** there's no written AI policy. The one maintainer comment in `policy.md` (#3576) is neutral about Copilot's suggestions. The body's disclosure is enough.

**Nits**

- `CHANGELOG.md:29`: the entry says `see #XXXX`. `CONTRIBUTING.md:7-37` asks for a changelog entry and CI checks for one, so it needs the real PR number once the PR exists. Basis: read
