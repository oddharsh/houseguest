I've finished reading the diff, the `file_name` callers and the policy files; this is the review.

**Important: 1, Nit: 2, Pre-existing: 0**

The core fix is correct and small. One `file_name` caller changes behavior in a way the PR description doesn't mention.

### Important

**1. The fix also changes file-type matching (`-t`/`-T`), but the description only covers hidden files and no test covers it.**
- **Why it spreads:** `file_name` in `crates/ignore/src/pathutil.rs:142` is shared. `Types::matched` in `crates/ignore/src/types.rs:275` also calls it.
- **Before:** names ending in `.` (e.g. `foo.`, `Makefile.`) got `None` from `file_name`. With a type selected they were `Match::Ignore` (`types.rs:277-279`), and with only negated types they were `Match::None` (`types.rs:280-282`).
- **After:** they reach `self.set.matches_into(name, …)` and are matched against the type globs. A concrete case:
  - Command: `rg --type-add 'x:*' -tx --files` in a dir containing `foo.`.
  - Before, `foo.` was left out. After, it is listed.
  - `-T` flips the same way: a negated type whose glob matches `foo.` used to let it through and now excludes it.
- **What to change:** this is probably also a fix. But the title and body only talk about hidden files ("ignore: treat dotfiles ending in a dot as hidden"), and a reviewer reading them won't expect `-t`/`-T` output to change. Either:
  - say in the body that type matching changes too, and add one test in `types.rs`'s test module (`matched` on `foo.` with a selected type) that would catch a regression, or
  - explain why it doesn't matter.

### Nit

**1. The doc comment on the function you rewrote still describes the old rule.** `crates/ignore/src/pathutil.rs:138-141` says "If the path terminates in `.`, `..`…". That reads exactly like the old byte check this PR removes. Suggested wording: "If the final component is `.` or `..`, or the path consists solely of a root or prefix…". This also fixes the existing typo "root of prefix". With that, the new inline comment at lines 157-158 isn't needed.

**2. The tests overlap.**
- `hidden_trailing_dot` (`pathutil.rs:208-217`) and the walker test `hidden_with_trailing_dot` (`walk.rs:2400-2433`) check the same thing. The walker test is the one the body says fails without the fix.
- `file_name_basic` (`pathutil.rs:180-185`) tests behavior that hasn't changed.

Keeping `file_name_dot_components`, `file_name_trailing_dot` and the walker test is enough to catch a regression; the other two tests can go. Not blocking.

### Checked and fine
- **Policy:** I can't quote a CONTRIBUTING or AI_POLICY rule this PR breaks, and the body reads as written in the contributor's own words.
- **Windows:** `file_name_trailing_dot` and `hidden_trailing_dot` aren't gated to Unix. That's fine: `std::path::Path::file_name` returns `Some("a.")` / `Some("...")`, and returns `Some("a")` for `a/.`, so `!is_hidden_path("a/.")` still holds.
- **Trailing slash:** a path like `a/.foo./` returns `Some("")` both before and after, so nothing changes there.
- **Duplicates:** no CHANGELOG entry or earlier work on this.

I'd merge this once the type-matching change is described in the body and has a test.

Lean: -15 lines possible (drop `file_name_basic` and `hidden_trailing_dot`, plus the inline comment once the doc comment is fixed)
