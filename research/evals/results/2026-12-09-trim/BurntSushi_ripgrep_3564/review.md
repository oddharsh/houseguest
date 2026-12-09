Important: 0, Nit: 3, Pre-existing: 0
No blocking issues

I read the diff, the body, `AI_POLICY.md`, `CONTRIBUTING.md`, and both callers of `pathutil::file_name`. With Bash denied, I couldn't run `cargo test` or `git log`, so I haven't verified the body's claims that the tests pass and that the walker test fails on base.

The fix looks right. Before the PR, the Unix `file_name` returned `None` for any path whose last byte was `.`. `std::path::Path::file_name` doesn't do that: it returns `"foo."` for `foo.`. So the old code had drifted from the std behavior the non-Unix branch defers to. Paths whose last component is exactly `.` or `..` (`a/.`, `a/..`, `/a/b/..`) still return `None`, and `file_name_dot_components` pins that. The empty-path check at `pathutil.rs:152` still matters, because without it `""` would return `Some("")`.

### Nits

1. **The body leaves out the second caller.** `crates/ignore/src/types.rs:275` also calls `file_name`, so `-t`/`-T` matching changes too. Before the PR, a file named `Makefile.` returned `None` there. That meant `Match::None` with no type selected, and `Ignore` when a type was selected. Now the name goes through the glob set, so a glob like `Makefile.*` can match it. That's the more correct result, but one sentence in the body ("this also lets file-type globs see names ending in `.`") would stop a maintainer from finding it on his own.

2. **The doc comment on `file_name` is now ambiguous.** `pathutil.rs:140` says "If the path terminates in `.`, `..`...". Read literally, "terminates in `.`" describes the bug this PR removes. That line sits just outside the hunk, but the diff changes what it should mean. "If the final component is `.` or `..`" matches the new code, and then the inline comment at `pathutil.rs:157-158` can go.

3. **`file_name_basic` (`pathutil.rs:180-185`) tests nothing this PR touches.** Plain names already worked before the change. Either drop it or fold it into `file_name_trailing_dot` as the presence case beside the `None` cases.

### Policy

`AI_POLICY.md` requires a human who can explain the change in their own words and bans autonomous agents. The body is plain, specific prose with a repro, nothing in it reads as pasted AI output, and it makes no claims beyond what the diff shows. I see nothing that breaks the policy. Whoever submits it still has to be ready to answer review questions themselves.

Lean: -6 lines possible (`file_name_basic`, plus the inline comment once the doc comment is fixed)

Would merge after the body mentions the `types.rs` effect, or without it.

---

### Teaching note

This review used lens 4, docs as the oracle for intent. The old code said "`.` or `..`" in its doc comment and then checked "last byte is `.`", which is a looser condition than the one written down. The non-Unix branch had a second statement of intent: `std`'s `file_name`. Two implementations that should agree were the strongest evidence that the Unix one was the bug. The same shape shows up in `is_file_name` at `pathutil.rs:123-136`, where the Unix branch looks for a `/` byte and the non-Unix branch asks `std` for the parent.

**Background.** A differential test runs 2 implementations on the same generated inputs and fails on any input where their outputs differ. Here the reference is `Path::new(p).file_name()`, and the code under test is the Unix fast path in `pathutil::file_name`.

**Where to look.** Compare the Unix `imp` at `pathutil.rs:146-163` with `std`'s result for 3 inputs: `"a/."`, `"a/"`, and `"a/b/"`.

**To check yourself:** for which of those 3 inputs does the patched Unix `file_name` still disagree with `std`, and does that disagreement change any hidden-file result?

Hint: start with `"a/"`. Work out what `memrchr` finds and which bytes land in `name`, then check what `std` does with a trailing slash.
