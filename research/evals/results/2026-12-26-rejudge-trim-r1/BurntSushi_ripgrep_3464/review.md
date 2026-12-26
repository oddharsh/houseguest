I'd ask for changes before merging this. The goal is fine, but the diff wraps two errors in depth twice and leaves one Windows twin without depth at all. I reviewed by reading only, because shell access was denied: nothing was built or tested. The review inputs were under `trim2-r1/BurntSushi_ripgrep_3464`, not `base/...`; I treated them as the same PR.

Important: 2, Nit: 2, Pre-existing: 0

### Important

**1. Depth is now added twice in `from_entry` and `from_entry_os`**

- `crates/ignore/src/walk.rs:330-333` (`DirEntryRaw::from_entry`, `ent.file_type()` error)
- `crates/ignore/src/walk.rs:343-346` (Windows `DirEntryRaw::from_entry_os`, `ent.metadata()` error)

Both closures already wrapped the error in depth on the next line: `Error::WithDepth { depth, err: Box::new(err) }`. The PR adds `.with_depth(depth)` to the inner error too. A failing `file_type()` now produces `WithDepth{d, WithPath{p, WithDepth{d, Io}}}`.
- `Error::depth()` (`lib.rs:252-258`) and `Display` (`lib.rs:339`) give the same output either way, so this change does nothing for them.
- `Error` is a public enum, though. Downstream code that matches `WithDepth { err, .. }` and then expects `WithPath` now finds a second `WithDepth` there.
- These two errors already had a depth, so they never needed this change. The fix is to revert these two hunks, or drop the outer wrapper.

**2. The Windows `metadata_internal` was skipped, but its Unix twin was changed**

- `crates/ignore/src/walk.rs:294` (Windows `DirEntryRaw::metadata_internal`) still builds `Error::Io(io::Error::from(err)).with_path(&self.path)` with no depth.
- The `#[cfg(not(windows))]` version right below it at `walk.rs:304-306` now adds `.with_depth(self.depth)`.
- Concrete case: an entry with `follow_link = true` whose target's `fs::metadata` fails. `DirEntry::metadata()` then gives `err.depth() == Some(n)` on Unix and `None` on Windows. That is the exact thing the PR says it fixes ("add depth … where we know the appropriate depth"), and `self.depth` is right there.
- The Windows side also keeps the redundant `io::Error::from(err)` that the PR removes elsewhere.

### Nits

- **An existing helper already does the Walkdir arm** (`walk.rs:181-185`). `walkdir::DirEntry::metadata()` returns a `walkdir::Error` that already carries the entry's depth and path. `Error::from_walkdir(err)` (`lib.rs:285-305`, already used at `walk.rs:1130`) builds exactly `WithPath{path, WithDepth{depth, Io}}` from it. Using it replaces three lines with one, and the depth comes from walkdir's own value. I recalled walkdir's behaviour from memory because its source isn't in the local registry. Holds if: walkdir's `DirEntry::metadata` error is built with `Error::from_entry` (sets both `depth` and `path`), as in walkdir 2.x.
- **The body is thin.** It doesn't say why depth on these errors matters, or who reads `Error::depth()`; nothing in ripgrep itself does for these paths. No test checks that `depth()` returns `Some` for any of the new cases, and a test would have caught both Important findings.

### Not flagged

- The nesting order here (`with_depth` then `with_path`, so the path is outermost) matches `from_walkdir`. Elsewhere the repo uses the opposite order (`walk.rs:1507-1509`, `1902`, `1906`). `depth()` handles both, so I'm not raising it.
- Dropping `io::Error::from(err)` where `err` is already an `io::Error` is a harmless cleanup.
- There's no sign of AI use, so the AI policy has nothing to apply to.

Lean: -2 lines possible (use `from_walkdir` in the Walkdir arm; revert the two redundant inner `with_depth` calls, which nets 0 lines).
