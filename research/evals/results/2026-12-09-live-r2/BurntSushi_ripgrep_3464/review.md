Important: 3, Nit: 0, Pre-existing: 0

### Important

**1. Two depth wrappers on the same error in `from_entry` / `from_entry_os`.** Bug class: an error that already gets a `WithDepth` wrapper now gets a second one inside it.
- `crates/ignore/src/walk.rs:331-332` (`DirEntryRaw::from_entry`)
- `crates/ignore/src/walk.rs:344-345` (Windows `DirEntryRaw::from_entry_os`)

Before this PR, these closures already built `WithDepth { depth, WithPath { path, Io } }`. The PR adds `.with_depth(depth)` inside, so a failed `ent.file_type()` (for example, the entry is removed between `readdir` and the `file_type` call) now returns `WithDepth{d, WithPath{p, WithDepth{d, Io}}}`. `Error::depth()` (`lib.rs:252-258`) only reads the outermost layer, so the inner wrapper has no effect. It's just an extra box and a confusing shape for anyone matching on the enum. The PR's own pattern elsewhere (`with_depth(..).with_path(..)`, matching `Error::from_walkdir` at `lib.rs:297-302`) already covers this. Fix: revert these two hunks. The existing code already did what the PR wants here.

**2. Only the Unix version gets the change; the Windows twin is left out.** Bug class: depth added to one `#[cfg]` arm but not its sibling.
- `crates/ignore/src/walk.rs:298-306` (non-Windows `metadata_internal`) now adds `.with_depth(self.depth)`.
- `crates/ignore/src/walk.rs:288-295` (Windows `metadata_internal`) still returns `Error::Io(io::Error::from(err)).with_path(&self.path)` with no depth.

Case: in a parallel walk with `follow_links(true)`, `DirEntry::metadata()` on a dangling symlink returns `err.depth() == Some(n)` on Linux and `None` on Windows. That makes the same public API behave differently per platform. The PR changed `from_path` for both cfgs (`:393`, `:412`), so this one looks missed, not skipped on purpose.

**3. No motivation and no test for a change to a public API's output.** `Error::depth()` is public in the `ignore` crate. The body is one sentence ("in more cases where we know the appropriate depth") with no linked issue, no caller that needs the depth, and no example. Nothing in ripgrep itself reads `Error::depth()` from these paths: `WalkEventIter` at `walk.rs:1205` uses `walkdir::Error::depth`, not this one, and `Display` for `WithDepth` just passes through (`lib.rs:339`), so `rg` output doesn't change.

No test was added. A dangling symlink under a temp dir, walked with `follow_links(true)` through `WalkParallel` and asserting `err.depth() == Some(1)`, would catch a regression. The existing `walk.rs` test module already builds temp trees and symlinks.

`AI_POLICY.md` (linked from `CONTRIBUTING.md`) says "A high bar is held for all contributions to this project". A maintainer here will ask "who needs this?" before reviewing the error shape.

### Lean
- `walk.rs:331` and `walk.rs:344`: drop the added `.with_depth(depth)`. The outer `Error::WithDepth` on the next line already sets it.

Lean: -2 lines possible (two hunks reverted to base)

I wouldn't merge as is: it needs a reason, the redundant wrappers removed, the Windows `metadata_internal` changed to match, and one test.
