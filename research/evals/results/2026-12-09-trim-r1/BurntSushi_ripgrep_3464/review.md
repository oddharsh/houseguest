Important: 2, Nit: 2, Pre-existing: 0

### Important

**1. Platform gap: depth is added on Unix but not Windows, in the same method the PR edits**

- `crates/ignore/src/walk.rs:294` is the `#[cfg(windows)] fn metadata_internal`. It still reads `.map_err(|err| Error::Io(io::Error::from(err)).with_path(&self.path))`, with no depth.
- The PR changed only its `#[cfg(not(windows))]` twin at `walk.rs:304-306` to `Error::Io(err).with_depth(self.depth).with_path(&self.path)`.
- Concrete case: in the parallel walker with `follow_links(true)`, a symlink entry whose target is removed between the walk and the user's call to `DirEntry::metadata()`. On Linux and macOS, `err.depth()` returns `Some(n)`. On Windows it returns `None`.
- Elsewhere the PR covers both platforms: `from_path` has both its `cfg(windows)` (`walk.rs:393-394`) and `cfg(unix)` (`walk.rs:412-413`) versions changed. So this one looks missed, not chosen.
- The body says depth is added "in more cases where we know the appropriate depth", and `self.depth` is known here on Windows too.
- A maintainer would ask for the Windows arm to match so `Error::depth()` behaves the same on every platform.

**2. Redundant change: depth is wrapped twice where it was already set**

- `crates/ignore/src/walk.rs:331` (`from_entry`) and `crates/ignore/src/walk.rs:344` (`#[cfg(windows)] from_entry_os`) now read:
  ```rust
  let err = Error::Io(err).with_depth(depth).with_path(ent.path());
  Error::WithDepth { depth, err: Box::new(err) }
  ```
- The very next line already wrapped the error in `WithDepth { depth, .. }`. So before this PR, `Error::depth()` on these errors already returned `Some(depth)`. See `lib.rs:252-258`: `WithDepth` returns its depth directly.
- After the PR the error is `WithDepth{depth, WithPath{path, WithDepth{depth, Io}}}`: the same depth twice, with no change in behaviour for `depth()`, `Display`, `io_error()`, or anything else.
- These two sites aren't "more cases". They show the surrounding lines weren't read. A maintainer would ask for them to be reverted. Then the diff only touches places that actually lacked depth: Walkdir `metadata`, Unix `metadata_internal`, both `from_path` versions, and `path_equals`.

### Nits

- **Wrapping order differs from the rest of the file.** Existing code in `walk.rs` puts depth outermost: `.with_path(..).with_depth(..)` at `walk.rs:1508-1509` and `walk.rs:1902/1906`. Every new site in this PR does `.with_depth(..).with_path(..)` (`walk.rs:183-184, 305, 394, 413, 1998`). `Error::depth()` looks through `WithPath`, so the result is the same, but matching the existing order would be tidier.
- **Thin body, no test.** The body doesn't say who needs `Error::depth()` on these paths (ripgrep's own binary never calls it), and no test shows `depth()` going from `None` to `Some`. One sentence on the use case, or a small test (for example, a dangling symlink under `follow_links(true)` in the parallel walker), would make the change easier to accept.

I would not merge this as it stands. The fix is small: add depth to the Windows `metadata_internal`, and drop `.with_depth(depth)` from lines 331 and 344. With those two changes it's a reasonable, low-risk library improvement.
