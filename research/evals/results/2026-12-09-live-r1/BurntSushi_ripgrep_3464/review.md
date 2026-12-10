Important: 2, Nit: 1, Pre-existing: 0

**Important**

1. **Depth is now added twice in `from_entry` and the Windows `from_entry_os`.** The diff adds `.with_depth(depth)` inside the closure, but the next line already wraps the result in `Error::WithDepth { depth, .. }`. The error comes out as `WithDepth{d, WithPath{p, WithDepth{d, Io}}}`.
   - `crates/ignore/src/walk.rs:331-332` (`ent.file_type()` failure)
   - `crates/ignore/src/walk.rs:344-345` (`ent.metadata()` failure, `#[cfg(windows)]`)

   These two sites already had depth before the PR, so the change adds nothing there, and it makes the `WithDepth { depth, err: Box::new(err) }` line just below it redundant. The fix is to revert both sites to the base `Error::Io(err).with_path(ent.path())`, or keep the new `.with_depth(depth).with_path(..)` and delete the outer `Error::WithDepth` line. Either way, exactly one depth wrapper should remain.

2. **No test covers the behavior the PR adds.** No test in the repo calls `err.depth()` (grep finds only `walk.rs:1205`, which reads it). Today's tests would pass with or without this patch. A concrete case that changes: a parallel walk with `follow_links(true)` over a directory that holds a dangling symlink `a/broken -> nope`. That reaches `DirEntryRaw::from_path(depth, path, true)` at `walk.rs:1759`. Before the patch the visited error's `depth()` is `None`; after it, it's `Some(1)`. That case is the real gain in this PR. Add one test for it in `walk.rs`'s `mod tests`, next to the existing symlink tests, so that dropping the wrapper is caught.

**Nit**

- `walk.rs:181-185`: `Error::from_walkdir` in `crates/ignore/src/lib.rs:285` already exists to convert a `walkdir::Error`, and it keeps the error's own depth and path. `walkdir::DirEntry::metadata` builds its error from the entry's own depth and path, so `Walkdir(ref x) => x.metadata().map_err(Error::from_walkdir),` gives the same result without building it by hand. It's what `walk.rs:1130` already does.
- The body is a single sentence. It doesn't name the case that motivated the change (e.g. the followed-symlink error in the parallel walker had no depth). A reviewer has to work out from the diff which of the seven sites actually gain anything. Three of them (`from_entry`, Windows `from_entry_os`, and the root `from_path(0, ..)` at `:1387`) either already had depth or don't need it.

No AI-policy finding. The body is short and plain, and nothing suggests an autonomous agent wrote it. The `io::Error::from(err)` → `err` cleanups at `:304`, `:331` and `:344` don't change behavior, since `err` is already an `io::Error`.

I wouldn't merge as-is. Fixing the double wrap and adding the dangling-symlink test would make it mergeable.

Lean: -5 lines possible (-2 by dropping the redundant `WithDepth` lines at `:332`/`:345`, -3 by using `map_err(Error::from_walkdir)` at `:181-185`)
