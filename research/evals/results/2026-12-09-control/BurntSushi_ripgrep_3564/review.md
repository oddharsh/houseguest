Important: 1, Nit: 2, Pre-existing: 1

The fix itself is right, and the walker test goes red on base for the reported reason. On base, `file_name(".hidden.")`, `file_name(".hidden..")` and `file_name("...")` all hit the `path.last() == Some(&b'.')` arm and return `None`, so all three get listed. The repro in the body matches the base code too. The one blocker is a second behavior change the body never mentions.

## Important

**1. The fix also changes `-t`/`-T` type filtering, and the body and tests only cover hidden files.**

`file_name` has 2 callers. The body names only `is_hidden_path_only` (`pathutil.rs:86`). The other is `Types::matched` at `crates/ignore/src/types.rs:275`:

```rust
let name = match file_name(path.as_ref()) {
    Some(name) => name,
    None if self.has_selected => {
        return Match::Ignore(Glob::unmatched());
    }
```

On base, any name ending in `.` returned `None` there. With a type selected, that file was always ignored. With HEAD it gets matched against the globs, so these files change behavior:

- `LICENSE.` now matches `-tlicense` through `LICEN[CS]E[.-]*` (`default_types.rs:136`). On base, `rg -tlicense` skipped it.
- `Dockerfile.` now matches `-tdocker` through `*Dockerfile*` (`default_types.rs:72`).
- `Kconfig.` now matches `-tkconfig` through `Kconfig.*` (`default_types.rs:126`).
- With only a negation like `-T license`, base returned `Match::None` for `LICENSE.`, so the file was searched. HEAD returns `Match::Ignore`, so it's now excluded.

This is probably the right behavior, and the same bug in a second place. A maintainer still has to find it on his own, and no test pins it. Fix: one sentence in the body saying type matching now sees these names, plus one test in `types.rs` (for example, `-tlicense` selecting `LICENSE.`) that fails on base.

## Nits

**2. The doc comment says the same thing as the new inline comment, and its wording caused the bug.** `pathutil.rs:140` still says "If the path terminates in `.`, `..`". That reads as "the last byte is `.`," which is how the old code read it. Reword it to "If the final component is `.` or `..`", then delete the inline comment at `pathutil.rs:157-158`. Its second sentence ("A real name that merely ends in a `.`, like `.foo.`, does.") narrates the fix and belongs in the commit message.

**3. "The tests in the `ignore` crate pass" has no output behind it.** This is minor. The AI policy (`AI_POLICY.md:15-18`) asks contributors to explain the change in their own words, and the rest of the body does. A one-line `cargo test -p ignore` count would back this sentence up, or it can go.

## Pre-existing

**4. The doc's root case doesn't match the Unix code.** `pathutil.rs:140-141` says a path that "consists solely of a root of prefix" returns `None` ("of" is a typo for "or"). On Unix, `file_name("/")` returns `Some("")` on base and on HEAD, because `memrchr` finds the slash and the slice after it is empty. The diff doesn't change this.

No lean findings. The hand-rolled Unix `file_name` predates the PR and avoids `std`'s component parsing. Swapping it for `Path::file_name` would also change `a/.` to return `a`, so the PR was right to keep it.

Would merge after finding 1 is disclosed and has a test.

---

**Lens: docs as the oracle for intent.** The bug came from a doc comment ("terminates in `.`") that a reader can take two ways, and the code followed the byte reading. Each caller of a shared helper also has its own idea of what that doc promises. That's why finding 1 came from asking "who else calls this?" before trusting the body's list of affected behavior. The same check applies to any private helper in `pathutil.rs`: `strip_prefix` has callers in both `dir.rs:28` and `gitignore.rs:24`.

**To check yourself**

Background: a *differential test* runs 2 implementations on the same inputs and compares their outputs. On Unix, `ignore` hand-rolls `file_name` for speed, while the non-Unix branch at `pathutil.rs:165-168` calls `std::path::Path::file_name`. For a path ending in `/.`, `std` throws away the trailing `.` component before it picks the last component.

Where to look: compare HEAD's Unix branch (`pathutil.rs:151-162`) with `std`'s behavior on the input `"a/."`, and note what each one returns.

If you ran a differential test of the Unix `file_name` against `std::path::Path::file_name` over generated paths, which input from the PR's own tests would report a difference, and is that difference a bug?

Hint: look at the test that the comment at `pathutil.rs:187-188` keeps off Windows.
