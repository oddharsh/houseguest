Important: 2, Nit: 2, Pre-existing: 0

I wouldn't merge this as it stands. The change is small and probably correct where it matters, but two of the six hunks do nothing, and no test shows the new depths. The CONTRIBUTING / AI_POLICY rules don't trip: the body is short and reads as written by a person. There's no `REVIEW.md` or other review guide (`docs/.guides` is empty).

### Important

**1. The `from_entry` / `from_entry_os` hunks don't change anything; they just add a second `WithDepth` wrapper.**
- **Where:**
  - `crates/ignore/src/walk.rs:331-332` (`from_entry`)
  - `crates/ignore/src/walk.rs:344-345` (Windows `from_entry_os`)
- **What happens:** both closures already wrapped the error in `Error::WithDepth { depth, err: Box::new(err) }` on the next line, so `Error::depth()` already returned `Some(depth)` before the PR (see `lib.rs:252-257`). The error is now built as `WithDepth{WithPath{WithDepth{Io}}}`: the same depth twice and an extra `Box`. You'd only write this if you didn't read the line under the one you changed.
- **Case:** when `ent.file_type()` fails at depth 2, `depth()` returns `Some(2)` both before and after this PR. Nothing changes except the nesting.
- **Fix:** revert both hunks. The removal of `io::Error::from(err)` there is a cleanup unrelated to depth and doesn't belong in this PR either.

**2. No test covers any of the paths that now report depth, and the body doesn't say who needs it.**
- **The gap:** the PR claims new behavior ("add depth … in more cases") but adds no test. Nothing would catch it if a later refactor dropped `.with_depth` again.
- **Where it can be tested:** at least one changed path is easy to hit.
  - `walk.rs:1759` calls `DirEntryRaw::from_path(depth, path, true)` when following symlinks in the parallel walker.
  - With a dangling symlink at `a/broken` and `follow_links(true)`, the `fs::metadata` call at `walk.rs:413` fails. Before this PR the error had no depth (`depth()` returned `None`). Now it should be `Some(2)`.
- **Ask:** add a `#[cfg(unix)]` test next to `symlinks()` (`walk.rs:2376`) using the existing `symlink` helper (`walk.rs:2073`) that asserts `err.depth() == Some(2)`.
- **Body:** one sentence on why a caller needs `depth()` on these errors would help the maintainer decide whether this is worth carrying.

### Nit

**3. The wrapper order is the reverse of the rest of the file.**
- **Where:** existing code nests path first, then depth:
  - `walk.rs:1507-1509` uses `Error::from(err).with_path(..).with_depth(..)`
  - `walk.rs:1902` and `walk.rs:1906` do the same
- **The PR:** every new site writes `.with_depth(..).with_path(..)`: `walk.rs:183`, `:305`, `:394`, `:413`, `:1998`.
- **Effect:** `depth()` works either way, because it recurses through `WithPath` (`lib.rs:254`). It's still a second convention in one file for no reason. Use `.with_path(p).with_depth(d)` to match.

**4. `walk.rs:182-184` rebuilds by hand what `Error::from_walkdir` (`crates/ignore/src/lib.rs:285`) already does.**
- `x.metadata()` returns a `walkdir::Error`, and walkdir builds that error with the entry's depth and path. I didn't open walkdir's source here.
- `from_walkdir` keeps both, giving the same `WithPath{WithDepth{Io}}` shape. So `Walkdir(ref x) => x.metadata().map_err(Error::from_walkdir),` replaces the three-line closure and the `x.depth()` call.

Lean: -9 lines possible (revert the two no-op hunks, use `from_walkdir` at :182)
