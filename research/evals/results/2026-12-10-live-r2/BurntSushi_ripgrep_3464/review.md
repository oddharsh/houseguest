Important: 3, Nit: 1, Pre-existing: 0

The idea is fine and the change is small. I wouldn't merge it as is: one platform is missed, two of the six edits do nothing, and there's no test.

**Important**

1. **The Windows version of `metadata_internal` was missed, so `DirEntry::metadata()` errors carry a depth on Unix but not on Windows.**
   - The diff changes the `#[cfg(not(windows))]` `DirEntryRaw::metadata_internal` at `crates/ignore/src/walk.rs:304-306` to call `.with_depth(self.depth)`.
   - The `#[cfg(windows)]` version at `crates/ignore/src/walk.rs:294` still reads `.map_err(|err| Error::Io(io::Error::from(err)).with_path(&self.path))`.
   - Concrete case: the parallel walker with `follow_links(true)` reaches a symlink whose target is deleted before `metadata()` is called. On Linux, `err.depth()` returns `Some(n)`. On Windows it returns `None`.
   - Fix: apply the same `.with_depth(self.depth)` on line 294 (and drop the redundant `io::Error::from` there too).

2. **Two of the six edits add a second `WithDepth` where depth was already attached.** The body says these are new cases, but they aren't:
   - `crates/ignore/src/walk.rs:331-332` (`from_entry`)
   - `crates/ignore/src/walk.rs:344-345` (`from_entry_os`)
   
   In both places the next line already wraps the error in `Error::WithDepth { depth, err: Box::new(err) }`. Before the PR, `err.depth()` (`crates/ignore/src/lib.rs:252-258`) already returned `Some(depth)` for these errors. After it, the error is `WithDepth{WithPath{WithDepth{Io}}}`: nothing changes for callers, and the error just gets one more layer. Revert both hunks, or keep the inner `with_depth` and drop the outer `Error::WithDepth` wrapper. Either way only one should remain.

3. **There's no test, so neither the gap in finding 1 nor a future regression would be caught.**
   - This changes the observable result of the public `ignore::Error::depth()`: it now returns `Some` where it used to return `None` (for example, `DirEntryRaw::from_path` at `walk.rs:394`/`413` when a broken symlink is reached with `follow_links`).
   - Nothing in `crates/ignore/src/walk.rs`'s test module checks `Error::depth()` on any path.
   - The existing `symlink` helper (`walk.rs:2073`) makes it easy to add one test: create a dangling symlink under a subdirectory, walk with `follow_links(true)`, and assert `err.depth() == Some(2)`. That covers both `WalkBuilder::build()` and `build_parallel()`.

**Nit**

- **Two other errors produced while walking, where the depth is known, still go out without one.** The body only says "more cases", so this isn't blocking, but a follow-up would likely be asked for. These are the closest peers to the edited paths:
  - `is_same_file_system` (`walk.rs:2024`), called from `walk.rs:1665`, where `work.dent.depth()` is in scope.
  - The root `device_num` error at `walk.rs:1379`, which is always depth 0.

Lean: -2 lines possible (finding 2)
