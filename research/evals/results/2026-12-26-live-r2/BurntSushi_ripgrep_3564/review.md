I've finished reading the diff, its callers and the policy files, and I'm writing up the review now.

Important: 0, Nit: 2, Pre-existing: 1
No blocking issues

The fix is right. In base, `file_name()` on Unix returned `None` for any path whose last byte was `.`. That made `is_hidden_path_only` (`crates/ignore/src/pathutil.rs:85-91`) treat `.foo.` and `.dir.` as visible. The new check `name == b"." || name == b".."` at `pathutil.rs:159` limits `None` to real `.` and `..` components. Other inputs give the same result as before: `""` gives `None`, and `"a/"` and `"/"` still give `Some("")`. The Windows code path is untouched. The tests that aren't marked Unix-only also hold under `std::path::Path::file_name`: `"a."` gives `"a."`, `"a/..."` gives `"..."`, `"a/."` gives `"a"` (not hidden) and `"a/.."` gives `None`. The walker test covers both the default walk and `--hidden`. I couldn't run anything because Bash was denied here, so every basis below is read, not run.

### Nits

1. **The body leaves out a second caller whose behavior changes.** `file_name` is also used by file-type matching at `crates/ignore/src/types.rs:275`:
   ```rust
   let name = match file_name(path.as_ref()) {
       Some(name) => name,
       None if self.has_selected => { return Match::Ignore(Glob::unmatched()); }
       None => { return Match::None; }
   };
   ```
   In base, any file whose name ends in `.` skipped glob matching. With `-t` it got `Match::Ignore`; with only `-T` it got `Match::None`, so a negated type could never exclude it. Example: `rg --files --type-add 'dot:*.' -t dot` used to list nothing for a file `x.` and now lists it. `-T dot` used to keep `x.` and now drops it. This is also a fix, but it changes what `-t`/`-T` select, and the body only talks about hidden files. One sentence in the body would cover it, and maybe a `types.rs` test. Basis: read

2. **The doc comment above the changed function is now misleading.** It says "If the path terminates in `.`, `..`, or consists solely of a root of prefix, this will return `None`" (`pathutil.rs:139-141`). After this change a path that ends in `.` (like `a.`) returns `Some`. The comment should say "a `.` or `..` component". Basis: read

### Pre-existing

- `globset`'s own `file_name` (`crates/globset/src/pathutil.rs:18`) returns `None` only for `..`, so `foo/.` gives `Some(".")`. It doesn't share this bug, and the diff doesn't touch it. I'm listing it only so nobody assumes the two helpers now behave the same. Basis: read

### Lean
- `file_name_basic` (`pathutil.rs:180-185`) tests behavior this change doesn't touch.
- `hidden_trailing_dot` (`pathutil.rs:208-217`) checks the same thing the walker test `hidden_with_trailing_dot` (`walk.rs`) already checks end to end.

For "one good test per cause", the trailing-dot and dot-component `file_name` tests plus the walker test are enough.

Policy: the body reads as an ordinary first-person description and I found nothing in it that breaks `AI_POLICY.md`. Whether a human was involved can't be judged from the diff.

I would merge after the body mentions the type-matching change.

Lean: -16 lines possible
