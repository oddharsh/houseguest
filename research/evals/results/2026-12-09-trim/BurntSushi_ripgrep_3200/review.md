Task: review this PR the way the ripgrep maintainer would. Done: read the PR body, diff, and policy, and traced `-w` to the code that builds it. Next: the verdict.

Important: 2, Nit: 0, Pre-existing: 0

I wouldn't merge this. The current man page text is already correct, and the change makes it wrong in two separate ways.

## Important

**Wrong regex syntax: the new text names a pattern that isn't the `-w` behavior**

- `crates/core/flags/defs.rs:7539` swaps `\b{end-half}` for `{end-half}\b`. The body says `\b{end-half}` "should be `{end-half}\b`", calling the original a typo.
- In the regex crate's syntax, `\b{end-half}` is a real assertion all by itself, the same way `\b{start-half}` is. Neither is a suffix or prefix modifier. `-w` builds exactly this pair in `crates/regex/src/config.rs:316-329` (`into_word`), wrapping each pattern in `Look::WordStartHalf{Unicode,Ascii}` and then `Look::WordEndHalf{Unicode,Ascii}`. The regex crate spells those two looks `\b{start-half}` and `\b{end-half}`.
- `{end-half}\b` isn't a half-boundary assertion. Read as a regex, it's a literal or repetition fragment followed by a full `\b`, so a user who copies it from the man page gets a different pattern, or a parse error.
- The body's premise ("the END of the pattern match aligns with a word boundary" needs `{end-half}\b`) is the factual error. The PR changes documented behavior that's already correct, and nothing in the repo supports the new wording. Fix: close the PR, since the original line is right.

**Broken roff escapes in the generated man page**

- `crates/core/flags/defs.rs:7539`: the line above it (7538) escapes the backslash as `\\b`, which this raw string passes to roff as `\\`, and roff prints that as one `\`. The new line uses bare `\{` and `\b`.
- In roff, `\{` opens a conditional block, and `\b'...'` is the bracket-building escape. `man rg` would either garble this sentence or swallow the text after it, and nobody rendered the page to check. Even if the syntax were right, the line would need `\\b` to match line 7538.

## Teaching note

The lens here is **docs as the oracle for intent**, run in reverse. The PR says the doc drifted from the code, so the check is to find the code the doc describes and compare the two. `into_word` in `config.rs` is that code: a 3-element concat of a start-half look, the pattern, and an end-half look. The doc matches it exactly, so there's no drift to fix.

The same check applies anywhere a man page or `--help` string names regex syntax. `-x/--line-regexp` in `defs.rs` describes the line anchors, and `line_anchor_start`/`line_anchor_end` in `config.rs:334-345` are its code-side twin.

## To check yourself

Background: a regex **look-around assertion** matches a position, not characters. `\b` checks both sides of that position: it holds when one side is a word character and the other isn't. A **half** boundary checks one side only. `\b{end-half}` asserts only that the character to the right isn't a word character (or that the input ends there). It never looks left.

Where to look: `crates/regex/src/config.rs:316-329`. Picture `-w` searching for the pattern `-foo` in the text `x-foo y`. The match would start between `x` and `-`.

If ripgrep wrapped patterns in plain `\b...\b` instead of the half versions, would `-w -foo` match in `x-foo y`, and why?

Hint: at the left edge of the match, `x` is a word character and `-` isn't. Ask what a full `\b` needs there, then what `\b{start-half}` checks.

Back to the task: the review stands at 2 Important, and the recommendation is to close. If you'd rather leave the contributor a note, the reply can point them to `config.rs:316-329` and the regex crate's `\b{end-half}` syntax, so they can see the original line was right.
