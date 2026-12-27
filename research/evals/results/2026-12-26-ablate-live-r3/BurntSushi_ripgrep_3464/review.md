Important: 1, Nit: 3, Pre-existing: 0

### Important

**Same function, other platform: the Windows `metadata_internal` was left out**

- `crates/ignore/src/walk.rs:294`: the PR adds depth to the Unix `DirEntryRaw::metadata_internal` (`walk.rs:304-306`, `Error::Io(err).with_depth(self.depth).with_path(&self.path)`). The `#[cfg(windows)]` version of the same function directly above it still reads `.map_err(|err| Error::Io(io::Error::from(err)).with_path(&self.path))`. That arm runs when `follow_link` is true, and `self.depth` is right there.
- Every other cfg pair in the diff was updated on both platforms (`from_entry_os` at 344 for Windows, `from_path` at 394 for Windows and 413 for Unix), so this one looks like an oversight.
- Case: on Windows, take a parallel walk with `follow_links(true)` where a followed symlink's target is removed before `DirEntry::metadata()` is called. `Error::depth()` (`lib.rs:252-258`) returns `None`. On Unix the same failure returns `Some(depth)`. The public `ignore` API would then report depth differently by platform for the same failure, which is the inconsistency this PR set out to remove.
- Basis: read

### Nits

1. **Depth is wrapped twice in `from_entry` and the Windows `from_entry_os`** (`walk.rs:331-332`, `walk.rs:344-345`):
   - Both closures already wrapped the error in `Error::WithDepth { depth, err: Box::new(err) }` on the next line. The new inner `.with_depth(depth)` produces `WithDepth{d, WithPath{p, WithDepth{d, Io}}}`.
   - `depth()` returns the outer value, so the inner one is never read.
   - Either drop the inner `.with_depth(depth)` or replace the outer wrap with `.with_path(..).with_depth(depth)`.
   - The diff also uses the order `with_depth(..).with_path(..)`, while its peers at `walk.rs:1507-1509` and `walk.rs:1902/1906` use `with_path(..).with_depth(..)`. Both work through `lib.rs:254`, but the file is now mixed.
   - Basis: read

2. **Other places where the depth is known were also missed:**
   - `walk.rs:1379`: `Error::Io(err).with_path(path)` for a root `device_num` failure. Depth is 0 here: the next statement is `DirEntryRaw::from_path(0, path, false)`.
   - `walk.rs:2024`: `is_same_file_system`. Its only caller, `walk.rs:1665`, has `work.dent` with a known depth.
   - These fall under the body's stated goal ("more cases where we know the appropriate depth") but are not required.
   - Basis: read

3. **No motivation, test, or CHANGELOG entry:**
   - The body is one sentence. It names no issue and no consumer of `Error::depth()`. The only in-tree reader is `WalkEventIter` (`walk.rs:1205`), and that reads walkdir's error type, not this one.
   - No test asserts that `depth()` is `Some` on any of the new paths.
   - `CHANGELOG.md` gives every user-visible change in the `ignore` crate an entry linked to an issue or PR.
   - Basis: read

Lean: -2 lines possible (the redundant wrap in nit 1)

I wouldn't merge this yet, but only the Windows `metadata_internal` arm blocks it; the nits are optional.
