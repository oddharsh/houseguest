Important: 0, Nit: 2, Pre-existing: 0
No blocking issues

I couldn't run anything: Bash was denied in this session. So I didn't run the test or try any of the body's examples. These findings come from reading the code, and the behaviour I describe is what the code should do, not what I saw it do.

The fix is small and targeted. In `src/black/comments.py:269-273`, an own-line standalone `# fmt: skip` whose previous leaf is `NEWLINE`, `INDENT` or `DEDENT` is now ignored. That is exactly the rule the non-standalone branch already applies at `comments.py:281-282`, so the two branches now agree. The other cases keep their old behaviour:
- **Start of file** (`prev is None`): still returns True.
- **`# fmt: off` alone:** still returns True.
- **Inside brackets:** the previous leaf there is never whitespace, so nothing changes.

Putting this in the Stable section matches recent entries in `CHANGES.md`: the fmt: skip crash fixes #5522, #5538, #5584, #5588 and #5597 all sit there. The stability policy in `docs/the_black_code_style/index.md` allows crash fixes and changes to code Black hasn't formatted before. The old output wasn't stable when the statement above the comment was unformatted: once Black removed the blank line, the next pass no longer skipped that statement and formatted it. So files that already pass Black shouldn't be affected, except possibly the "extra blank line" variant, which I couldn't run to check. The body's check of 162 corpus files, with byte-identical output, supports this. The test case covers both module level and a method, and the AI disclosure is present.

### Nits

1. **The checklist claim is a bit stronger than the change** (`pr-body.md:33`). "Code that formatted before formats the same" isn't literally true. Take `x = 1\n\n# foo  # fmt: skip\n`. On `base` it formats without error, and Black removes the blank line. Here the blank line stays, which is the point of the fix. The policy allows this because the input wasn't Black-formatted, but the wording should say that instead: "output only changes for input that wasn't already Black-formatted."

2. **A combined `off`/`skip` comment after a blank line is now ignored** (`src/black/comments.py:273`). The new early return only looks at `is_fmt_skip`, so a comment where both flags are true also returns False. For example: a blank line, then `# fmt: off  # fmt: skip` on its own line, then a `# fmt: on` later. Before, this went into fmt-off handling. Now it's ignored and the region below may be reformatted. This only matches what the non-standalone branch already does for the same comment without a blank line (`comments.py:279-282`), so it's consistent and rare. Writing the check as `is_fmt_skip and not is_fmt_off and ...` would keep the old behaviour, or a test could record the choice. Holds if: before this PR, `generate_ignored_nodes` treated a combined `# fmt: off  # fmt: skip` standalone comment as fmt: off rather than as skip. I couldn't run it to confirm.

I would merge this, with the body's checklist wording tightened.
