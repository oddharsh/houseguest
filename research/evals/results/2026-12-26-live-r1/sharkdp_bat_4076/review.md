Important: 1, Nit: 1, Pre-existing: 1

I checked the fix itself and found it correct. In UTF-16BE a newline is the bytes `00 0A`. The first-line reader in `try_new` already stops at that newline, then the old code kept reading into line 2. The new even-length check skips that extra read only when the `00 0A` sits on a character boundary. The first line always starts with the 2-byte BOM, so an even length means the `0A` really is a newline. When the `0A` byte belongs to another character, like U+4E0A in the `utf16be` test, the length is odd and the old extra read still runs. The new test is a real regression check: on the base code, `test_UTF-16BE.txt` prints "hello world" and "this is a test" together as line 1. The repo has no review guide (no `REVIEW.md`, `AGENTS.md` or reviewer prompt).

## Important

**1. The CHANGELOG entry uses a placeholder instead of the PR number.** This is in `CHANGELOG.md:9`: `... see #XXXX (@cindykrafft)`. `CONTRIBUTING.md:39-44` says entries "must follow this format: `- Short description of what has been changed, see #123 (@user)`" and "Please replace `#123` with the number of your pull request (not issue) and `@user` by your GitHub username." Replace `#XXXX` with the real number once the PR is open, before asking for review.

## Nit

**1. The comment sits inside the `else if` condition** (`src/input.rs:294-298`). It falls between `content_type == Some(ContentType::UTF_16BE)` and `&& !(...)`, which splits one condition across a comment block and reads awkwardly. Elsewhere in this file, comments go above the statement or inside the block. Two clearer options:
- Move the comment above the `else if`.
- Keep the original `else if` and put a nested `if !(len even && ends_with 00 0A)` with the comment inside the branch.

## Pre-existing

**1. `read_utf16_line` (`src/input.rs:382-388`) has no alignment check.** It ends a line whenever the buffer's last two bytes are `00 0A` (BE) or `0A 00` (LE), even when those bytes are halves of two different characters. For example, a later BE line containing U+0100 followed by U+0A41 is the bytes `01 00 0A 41 …`. The first `read_until(0x0A)` returns `01 00 0A`, the buffer ends in `00 0A`, and the line is split mid-character. LE has the same problem, e.g. U+0A41 followed by U+0100. This PR adds the even-length check only for the first line, so the first line is now stricter than every later line. The diff doesn't make this worse, though, and it belongs in a separate PR, for example one that checks `buf.len() % 2 == 0` inside `read_utf16_line`.

The body's claims match the code. The AI disclosure is there, and I found no maintainer comment rejecting AI-assisted PRs. Once the changelog number is filled in, I would merge this.
