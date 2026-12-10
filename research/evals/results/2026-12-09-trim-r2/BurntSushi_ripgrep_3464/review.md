Important: 2, Nit: 2, Pre-existing: 0

I'd request changes rather than merge. The change puts the same depth on the same error twice in two places, and it misses one platform. The body doesn't say why the change is needed.

## Important

### 1. The same depth is now wrapped twice, so two hunks do nothing

- **`crates/ignore/src/walk.rs:330-333`** (`DirEntryRaw::from_entry`)
- **`crates/ignore/src/walk.rs:343-346`** (Windows `DirEntryRaw::from_entry_os`)

Before this PR, both closures already added the depth by hand: `Error::WithDepth { depth, err: Box::new(Io.with_path(..)) }`. The PR adds `.with_depth(depth)` inside, so a failed `ent.file_type()` (or `ent.metadata()` on Windows) now builds:

```
WithDepth { depth, WithPath { path, WithDepth { depth, Io } } }
```

`Error::depth()` (`lib.rs:252-258`) stops at the outer `WithDepth`, so it returned `Some(depth)` before and still does. Nothing visible changes. The error just gets an extra box and repeats itself. A reader will wonder which of the two depths counts.

**Fix:** revert these two hunks, or drop the hand-built outer `Error::WithDepth { .. }` and keep only `Error::Io(err).with_depth(depth).with_path(ent.path())`. The second option matches the order `Error::from_walkdir` uses (`lib.rs:297-302`).

### 2. Windows `metadata_internal` wasn't updated, so the platforms disagree

**`crates/ignore/src/walk.rs:287-295`**

The `#[cfg(not(windows))]` `DirEntryRaw::metadata_internal` now adds the depth (`walk.rs:304-306`). Its `#[cfg(windows)]` twin, a few lines up, still maps to `Error::Io(io::Error::from(err)).with_path(&self.path)` with no depth.

**Case:** in a parallel walk with `follow_links(true)`, a symlink is found at depth 2 and then removed before `DirEntry::metadata()` is called. On Linux or macOS, `err.depth()` returns `Some(2)`. On Windows the same call returns `None`. Callers of the public `ignore::Error::depth()` now get different answers per platform for the same error. The PR changed the Windows `from_path` and `from_entry_os` (lines 344 and 394), so this one looks like an oversight.

## Nit

- **The body gives no reason or test.** "Add depth to more errors where we know the appropriate depth" doesn't say which caller needs `Error::depth()` here or what was going wrong. There's no linked issue and no test. `AI_POLICY.md` says "A high bar is held for all contributions to this project", and a public-API behavior change (`depth()` returning `Some` where it used to return `None`) needs at least a sentence of motivation.
- **The root `device_num` error still has no depth** (`crates/ignore/src/walk.rs:1379`). In the parallel walker, `Error::Io(err).with_path(path)` has no depth. But `DirEntryRaw::from_path(0, path, false)` eight lines later, for the same root path, now reports depth `Some(0)`. Both errors are about the same root, yet only one says depth 0. If the goal is "more errors where we know the depth", this one belongs too.

Lean: -4 lines possible. Remove the hand-built outer `Error::WithDepth { depth, err: Box::new(err) }` in `from_entry` (`walk.rs:330-333`) and Windows `from_entry_os` (`walk.rs:343-346`). The new `.with_depth(depth)` already does that job.
