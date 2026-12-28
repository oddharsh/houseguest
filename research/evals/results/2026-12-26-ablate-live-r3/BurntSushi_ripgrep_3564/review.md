Important: 0, Nit: 2, Pre-existing: 1
No blocking issues

I couldn't run anything (Bash was denied in this session), so every finding below comes from reading the code. The fix is correct. `crates/ignore/src/pathutil.rs:155-162` now returns `None` only when the last component is exactly `.` or `..`. Inputs like `foo/.`, `..` and `.` still return `None`, and roots like `./` still return `Some("")` just as they did before. The non-Unix branch (`pathutil.rs:167`) is unchanged. The walker test `walk.rs:2400-2433` covers the cause: without the fix, `.dir.` and `.dir./inner` would show up in the default walk. The new unit tests that aren't `cfg(unix)` also hold on Windows. There, `std`'s `Path::file_name("a/.")` gives `Some("a")`, which isn't hidden, and `"a/..."` gives `Some("...")`. I would merge this after the body gets one more sentence (Nit 1).

**Nits**

1. **The body leaves out a second behavior change, in file-type filtering.** `file_name` has one other caller in the crate: `crates/ignore/src/types.rs:275`. Before this change, on Unix, any file whose name ended in `.` returned `None` there. That made `matched` return `Match::Ignore` whenever a type was selected (`types.rs:277-278`) and `Match::None` otherwise, so it never reached the glob set. Now `x.` gets matched against the type globs.
   - Example: with `--type-add 'any:*' -tany`, a file named `x.` used to be skipped and is now searched.
   - This is the right result, but it changes what `-t`/`-T` select, not just what's hidden. The body says only "treat dotfiles ending in a dot as hidden." One sentence naming the effect on `-t`/`-T` would save the maintainer from finding it himself.
   - Basis: read (`types.rs:275-283`, old `pathutil.rs` lines removed in the diff).

2. **There's some test overlap (lean).**
   - `file_name_basic` (`pathutil.rs:180-185`) tests behavior this PR doesn't touch.
   - `hidden_trailing_dot` (`pathutil.rs:208-217`) checks what `file_name_trailing_dot` plus `hidden_with_trailing_dot` in `walk.rs` already pin down.
   - ripgrep usually adds one regression test per cause. The walker test plus `file_name_trailing_dot`/`file_name_dot_components` are enough.
   - Basis: read.

**Pre-existing**

- The doc comment at `crates/ignore/src/pathutil.rs:138-141` says `file_name` returns `None` when the path "consists solely of a root of prefix" (also note the typo "of" for "or"). On Unix, `file_name("/")` and `file_name("a/")` return `Some("")`. That was true before the PR, and the diff doesn't make it worse. Basis: read (`pathutil.rs:152-162`).

**Policy**

`AI_POLICY.md` requires a human in the loop and the PR body written in the contributor's own words, and it says PRs that appear to be from autonomous agents will be closed. The body doesn't say whether AI was used. Nothing in the repo can settle that question, so it's for the contributor to confirm, not a code finding.

Lean: -16 lines possible
