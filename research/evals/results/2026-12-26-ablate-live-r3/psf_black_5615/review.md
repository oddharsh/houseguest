Important: 0, Nit: 2, Pre-existing: 0
No blocking issues

I couldn't run anything. The sandbox denied every Bash command after the first, so I couldn't format files on base or HEAD or run the test suite. Every finding below comes from reading the code.

The change is one condition in `_is_valid_standalone_fmt_comment` (`src/black/comments.py:269-273`). It now sends an own-line `# fmt: skip` after a blank line to the same "previous leaf is whitespace, so ignore it" rule that `comments.py:281` already applied when there's no blank line. That is the root cause, the fix is in the shared function, and I can't find a smaller version.

The body's explanation matches the code:
- **Why the statement above got merged:** `_generate_ignored_nodes_from_fmt_skip` (`comments.py:876-877`) falls back to `parent.prev_sibling`. When the next statement is a compound statement (`class`/`def`) or the ENDMARKER, that sibling is the whole statement above, and `_handle_regular_fmt_block` folds it into a STANDALONE_COMMENT.
- **Stability:** on base, an own-line skip after a blank line always ended up hugging the statement above. The PR leaves that hugging form alone, because it takes the unchanged `COMMENT` path. So I don't see already-formatted stable output changing, which agrees with the body's 162-file check. The stability-policy exception for crash fixes (`docs/the_black_code_style/index.md:33-38`) covers putting this in stable style.

**AI policy:** there's no written rule, but cobaltt7's comments (#5372, #5407) say AI use is allowed if the author reviewed the code and the PR meets project standards. The disclosure is there and the change is small, targeted and tested, so I see nothing in the policy to hold it.

### Nits

1. **The test doesn't cover the crash the body leads with.** In `tests/data/cases/fmtskip_own_line_between_statements.py`, the `# a comment  # fmt: skip` / `y   =   [1,2]` part doesn't exercise the bug on base. Before `y`, `leaf.prev_sibling` and `expr_stmt.prev_sibling` are both None (`comments.py:867-877`), so no nodes are ignored either way. The regression is only caught by the `class A` and `def g` parts. The crash from the body (an import, then `# foo  # fmt: skip`, then a blank line at end of file, where the ignored node comes from the ENDMARKER's `prev_sibling`) is in no test. A maintainer would likely ask for the end-of-file case, since that's what the CHANGES entry describes ("could crash with 'produced different code on the second pass'"). Basis: argued (I traced the ignored-node path by reading it; I didn't run base to confirm which parts of the test fail there).

2. **A combined `# fmt: off  # fmt: skip` after a blank line is now ignored.** `contains_fmt_directive` (`comments.py:1121-1135`) matches both directives in `# fmt: off  # fmt: skip`, so `is_fmt_off` and `is_fmt_skip` are both True. On base, the `STANDALONE_COMMENT` branch returned True, so this:
   ```python
   x = 1

   # fmt: off  # fmt: skip
   y   =   1
   # fmt: on
   ```
   kept `y   =   1` untouched. With the new `comments.py:273`, the result is False because `prev` is NEWLINE, so the `fmt: off` is dropped and `y` gets formatted. Without the blank line, base already ignored it (via `comments.py:281`), so the PR only makes the two cases consistent. But this does change output for already-formatted files that contain this combination. Adding `not is_fmt_off and` to the condition would keep the old behavior. Basis: argued (I read the branch but didn't run the input on base or HEAD).

I'd merge this once the end-of-file test case is added; that addition is optional.
