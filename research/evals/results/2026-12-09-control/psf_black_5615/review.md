No blocking code bugs turned up. One claim about the stability policy needs proving before I'd merge. I couldn't run Black here because Bash was denied, so everything below comes from reading `src/black/comments.py`, the diff, CHANGES.md and `docs/the_black_code_style/index.md`.

Important: 1, Nit: 4, Pre-existing: 0

### Important

**1. The claim that this leaves already-formatted code alone is unproven for the one case the body names: a blank line and an own-line `# fmt: skip` in the middle of a file.**

- **The rule.** The Stability Policy (`docs/the_black_code_style/index.md:29-30`) says: "If code has been formatted with _Black_, it will remain unchanged when formatted with the same options using any other release in the same calendar year."
- **The claim.** The checklist answer files this under stable: "A crash fix, so stable as the policy allows; code that formatted before formats the same." CHANGES.md:51 puts it under "Stable style."
- **Why I doubt it.** The body says the bug also hits inputs that don't crash: "in the middle of a file an extra blank line can appear instead." On `main`, the statement above the comment is skipped, so it keeps its unformatted spacing (`x   =   1`), and the blank lines around it shift. If `main`'s output for that input is stable under `main`, it is Black-formatted code. This PR then reformats it: `x   =   1` becomes `x = 1`, and the extra blank line goes away. That breaks the policy for files formatted with 26.x.
- **The evidence offered.** The 162-file corpus check shows identical output on both branches. It only shows those files have no own-line `# fmt: skip` after a blank line. It says nothing about files that do.
- **How to check.** Run `main` on the mid-file input from `tests/data/cases/fmtskip_own_line_between_statements.py` (the `x   =   1` / blank / `# a comment  # fmt: skip` / `y = ...` block, and the `class A` block). Run `main` again on its own output to confirm it's a fixed point. Then run HEAD on that output.
  - If HEAD changes it, the fix belongs under `--preview` (a new preview feature in `mode.py`, gated where the new branch is). Only the crashing shape could stay in stable.
  - If HEAD doesn't change it, put that one-line result in the body in place of the bare assertion.

### Nits

**2. Lean: the new guard repeats a check that already exists three lines down.** At `src/black/comments.py:273`, `prev.type in WHITESPACE` for `# fmt: skip` is already the job of line 281, and `prev is not None` repeats line 275. A shorter version lets standalone `# fmt: skip` fall through to those checks:

```python
if comment.type == STANDALONE_COMMENT and not is_fmt_skip:
    return True

prev = preceding_leaf(leaf)
```

That drops the folded `not (a and b and c)`, the two-line comment, and the `prev =` move. Line 281 then states the rule once for both comment types. It behaves differently only for a comment holding both `fmt: off` and `fmt: skip`, which the fmt:off branch at line 279 would then also see.

**3. The test leaves out the crash the PR is named for.** The body's headline input is `import a` / `# foo  # fmt: skip` / blank line, which fails with "produced different code on the second pass." The new case file starts with `import os` and a blank line, which is a different shape. The case runner checks stability, so adding the 3-line crash input as its own case file pins the reported crash directly.

**4. Unbacked claim.** "The full test suite and the pre-commit hooks pass locally." has no output or command behind it. Given cobaltt7's comments on #5372 and #5407 ("we do expect you to look over what the AI did"), either drop it or name the commands and counts.

**5. Machine-written tells in the body.** The AI disclosure plus the "🤖 Generated with Claude Code" footer says the same thing twice; keep the plain disclosure sentence. The title, "Fix an own-line fmt: skip after a blank line skipping the statement above it," takes two reads. Something like "Fix own-line `# fmt: skip` after a blank line skipping the previous statement" puts the symptom first.

Lean: -3 lines possible.

---

Task: review psf/black PR 5615. Done: findings above. Next: none unless you want me to draft the reply.

**The lens here** is docs as the oracle for intent. The stability policy is the written contract, and the PR's checklist answer is a claim against it. The check that would settle it is a differential test: run the old Black and the new Black on the same input and compare. The input has to be the old version's own output, so you're testing exactly the code users already have checked in.

**To check yourself**

Background: a "fixed point" of a formatter is an input it leaves unchanged. Black's stability policy protects the fixed points of the current year's releases. A change may alter output for inputs that were never fixed points, but never for ones that were.

Where to look: `comments.py:270-273` changes behavior only when an own-line `# fmt: skip` follows a blank line. Trace what `main` does to `x   =   1` in that position. Ask whether `main`'s output, fed back to `main`, stays the same.

Which single run would tell you whether this PR can stay in the stable style?

Hint: you need two versions of Black and one input, and that input isn't the one from the test file.
