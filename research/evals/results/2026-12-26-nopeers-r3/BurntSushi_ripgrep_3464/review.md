Important: 2, Nit: 2, Pre-existing: 0

### Important

**Pointless code: the PR adds a depth layer where the error already has one**

1. `crates/ignore/src/walk.rs:331-332` (`DirEntryRaw::from_entry`) and `crates/ignore/src/walk.rs:344-345` (`DirEntryRaw::from_entry_os`). Before this PR, both closures already put depth on the error: line 332 and line 345 wrap the result in `Error::WithDepth { depth, err: Box::new(err) }`. The PR adds `.with_depth(depth)` inside those wrappers. The result is `WithDepth{depth, WithPath{path, WithDepth{depth, Io}}}`: the same depth twice, and an extra `Box` allocation on each error.
   - Nothing changes for a caller. `Error::depth()` at `crates/ignore/src/lib.rs:252-258` returns the outer `WithDepth` first, and `Display` at `lib.rs:339` passes straight through `WithDepth`.
   - The body says depth is added "in more cases where we know the appropriate depth", but these two cases already had it.
   - Fix: either drop these two hunks, or keep the inner `.with_depth(depth)` and delete the outer `Error::WithDepth { .. }` wrapper. The second option matches the `WithPath{WithDepth{Io}}` shape that `from_walkdir` builds (`lib.rs:297-303`).
   - Basis: read

**Only half of a `#[cfg]` pair was changed**

2. `crates/ignore/src/walk.rs:294`. The PR adds depth to the `#[cfg(not(windows))]` version of `DirEntryRaw::metadata_internal` (lines 304-306). It leaves the `#[cfg(windows)]` twin unchanged: `.map_err(|err| Error::Io(io::Error::from(err)).with_path(&self.path))`. `self.depth` is available in both.
   - The case: on Windows, `DirEntry::metadata()` fails for a parallel-walk entry with `follow_link` set (for example, a dangling symlink when following links). `err.depth()` returns `None` there but `Some(d)` on Unix.
   - That is the same function behaving differently by platform, which is exactly the gap this PR sets out to close. Neither the PR nor its body explains it.
   - Basis: read

### Nits

- **Two other sites with a known depth were skipped.** `crates/ignore/src/walk.rs:1379` builds the root-device error with `.with_path(path)` only, even though the root entry's depth is known (0). The body doesn't say whether this was skipped on purpose.
  - Basis: argued. I inferred that this site handles root paths only; I didn't read the surrounding loop.
- **The body gives no reason for the change.**
  - It doesn't say which caller needs `Error::depth()` on these errors, and links no issue.
  - The PR adds no test checking that `depth()` returns `Some` for any of the touched errors.
  - A one-line motivation would help, and so would a single test, e.g. `metadata()` on a dangling symlink with `follow_links(true)`.
  - Basis: read

Lean: -2 lines possible. Dropping the redundant inner `.with_depth(depth)` from the two `from_entry*` hunks returns them to their base text, so they leave the diff.
