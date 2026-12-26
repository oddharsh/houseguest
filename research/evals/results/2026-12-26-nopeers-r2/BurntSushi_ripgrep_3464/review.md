Important: 1, Nit: 1, Pre-existing: 0

## Important

**Redundant code: the PR wraps the same depth twice**

- `crates/ignore/src/walk.rs:331-332` (`DirEntryRaw::from_entry`)
- `crates/ignore/src/walk.rs:344-345` (`DirEntryRaw::from_entry_os`, Windows)

At both sites the closure already returned an outer `Error::WithDepth { depth, err: Box::new(err) }` before this PR. The PR adds `.with_depth(depth)` inside it as well:

```rust
let err = Error::Io(err).with_depth(depth).with_path(ent.path());
Error::WithDepth { depth, err: Box::new(err) }
```

The error is now `WithDepth{depth, WithPath{path, WithDepth{depth, Io}}}`. The same depth is stored twice. `Error::depth()` (`crates/ignore/src/lib.rs:252-257`) stops at the outermost `WithDepth`, so the inner one never changes what callers see. These two sites already reported their depth before the PR, so the PR's change here does nothing except add a redundant layer. A maintainer would ask why it's wrapped twice. The fix is to drop either the new inner `.with_depth(depth)` or the existing outer wrap; dropping the outer wrap makes these sites match the rest of the diff and `from_walkdir` (`lib.rs:297-302`, `WithPath(WithDepth(Io))`).

Basis: read

## Nit

- **The PR body gives no reason or test for the behavior change.** `pr-body.md` is one sentence: "Add depth to the Error objects in more cases where we know the appropriate depth." The change is visible through the public `Error::depth()`. After this PR it returns `Some` for errors from `DirEntry::metadata`, `path_equals`, and `from_path_os`, where it used to return `None`. The body names no issue, no consumer that needs the depth, and the diff adds no test. A sentence on why someone needs this, or an issue link, would make the PR easier to accept. Basis: read

Lean: -2 lines possible
