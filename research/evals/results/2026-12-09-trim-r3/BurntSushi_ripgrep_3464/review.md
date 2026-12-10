Important: 2, Nit: 2, Pre-existing: 0

**I would not merge this yet.** Both Important findings are in `crates/ignore/src/walk.rs`.

### Important

**1. Depth is now added twice to the same error**

- `crates/ignore/src/walk.rs:331` (`DirEntryRaw::from_entry`)
- `crates/ignore/src/walk.rs:344` (`DirEntryRaw::from_entry_os`, Windows)

Both closures already wrapped the error in `Error::WithDepth { depth, err: Box::new(err) }` (lines 332 and 345). Before this PR, `Error::depth()` on these errors already returned `Some(depth)` (`lib.rs:255`).

The PR adds `.with_depth(depth)` inside that wrapper as well. A failing `ent.file_type()` now builds `WithDepth{depth, WithPath{path, WithDepth{depth, Io}}}`: the same depth twice, one level apart.

- `depth()`, `Display`, `is_io()` and `io_error()` all give the same result as before, so these two hunks do nothing.
- They also break the code's one-depth-per-error structure.
- A maintainer reading this would ask why the double wrap is there.

Fix: revert both lines to `Error::Io(err).with_path(ent.path())`. The outer `WithDepth` already does this job.

**2. Windows `metadata_internal` was missed, so the two platforms now disagree**

- `crates/ignore/src/walk.rs:294`: the `#[cfg(windows)] DirEntryRaw::metadata_internal` still ends in `.map_err(|err| Error::Io(io::Error::from(err)).with_path(&self.path))`. It has no depth.
- `crates/ignore/src/walk.rs:304-306`: its `#[cfg(not(windows))]` twin was changed to `.with_depth(self.depth)`.

Concrete case: call `DirEntry::metadata()` on a followed symlink whose target has been deleted. `err.depth()` returns `Some(n)` on Linux and macOS but `None` on Windows.

The body says this adds depth "in more cases where we know the appropriate depth". `self.depth` is known here just as on Unix, and the Windows `from_path` and `from_entry_os` were changed in this same PR, so this looks like an oversight. Apply the same change at line 294.

### Nit

- **The body gives no reason for the change.** Nothing inside ripgrep calls `ignore::Error::depth()`: `core/` never reads it, and the only internal caller is `lib.rs:286` on walkdir errors. So the change is for library users, but the body names no issue or use case, and no test shows a depth that used to be missing. AI_POLICY.md asks contributors to explain changes "in your own words", and with a one-line body the maintainer has nothing to go on.
- **Two other sites with a known depth still have none.** At `walk.rs:1379` the root `device_num` error is always depth 0, like `from_path(0, …)` two lines below, but is left as `Error::Io(err).with_path(path)`. `is_same_file_system` at `walk.rs:2024` has the same gap, though fixing it would mean passing a depth into the function. Either fix them or say in the body that they're left out on purpose.

Lean: -2 lines possible (the two redundant `.with_depth(depth)` edits at `walk.rs:331` and `walk.rs:344`).
