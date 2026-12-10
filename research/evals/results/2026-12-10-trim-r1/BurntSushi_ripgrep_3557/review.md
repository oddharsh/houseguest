I've finished reading the diff and the matching code; here is my review.

Important: 0, Nit: 1, Pre-existing: 0
No blocking issues

**What I checked**

- **Matching gives the same results as before.** The new check `self.inner.opts.parents && self.inner.has_absolute_parent_rules` (`crates/ignore/src/dir.rs:600`) skips the loop over parent directories above the walk root (`dir.rs:633-666`). Inside that block, the loop does only two things:
  1. It matches the path against four sets of rules: custom ignore files, `.ignore`, `.gitignore` and `.git/info/exclude`.
  2. It updates `saw_git`.

  The new flag looks at exactly those four rule sets (`dir.rs:246-250`), and `Gitignore::is_empty` checks the whole glob set (`gitignore.rs:171`). So a file holding only whitelist rules (`!allowed`) still sets the flag. `saw_git` isn't read after that loop. The only later step that cares about repositories is `any_git` (`dir.rs:565`), and it is worked out earlier from every parent, whether or not the loop is skipped. The global and explicit ignore matching (`dir.rs:669-682`) uses the original `path`, because the absolute-path version only exists inside the skipped block. When every parent rule set is empty, skipping the loop changes nothing. That backs up the body's claim that repository boundaries still count, and `absolute_parent_repository_without_rules` tests it.
- **Flag handling.** Each parent inherits the flag with `|=` from the one above it (`dir.rs:246`), and child directories copy it (`dir.rs:453`). The `compiled` cache stores parent matchers by absolute path, and the chain of ancestors above any given path is always the same. So a cached matcher's flag is still correct when a different walk root reuses it. The starting matcher has no rules of its own, so `false` is the right initial value (`dir.rs:852`). `IgnoreInner` is only built in these two places, so no copy of it misses the new field.
- **Tests.** `absolute_parent_rules_through_empty_directories` covers all four rule sources, with an ignore rule, a whitelist rule and an unmatched path. It also puts empty directories between the root and the leaf, so it would catch the flag getting lost as it's passed down.
- **Policy.** The body is short, in plain prose, and doesn't quote any AI output. Nothing in the diff or body points to a breach of `AI_POLICY.md`.

**Nit**

- `pr-body.md:5`: The body gives numbers (13.4% faster, about half as many allocations, 1–4% faster, 3.3% slower on the control) but doesn't say how they were measured: no benchmark command, tool or run count. It's especially worth saying how the 3.3% slowdown was measured and whether it's noise, since the change only adds one boolean check on that path. A maintainer would likely ask before merging, but it doesn't block the code.

I'd merge this.
