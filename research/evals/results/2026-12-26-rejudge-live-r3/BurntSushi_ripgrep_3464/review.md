I'd request changes on this PR. The idea is fine and the nesting order matches the repo, but the change is incomplete and two of its sites add depth twice.

Important: 3, Nit: 1, Pre-existing: 0

### Important

**1. Some errors still have no depth even though the code knows it, including the Windows copy of a function this PR patched.**
The PR wraps errors as `WithPath{ WithDepth{ Io } }`, which matches the existing `Error::from_walkdir` (`crates/ignore/src/lib.rs:296-303`). These sites were skipped:
- `crates/ignore/src/walk.rs:294`: the `#[cfg(windows)]` version of `DirEntryRaw::metadata_internal`. Its `#[cfg(not(windows))]` twin at `walk.rs:304-306` now gets `.with_depth(self.depth)`, but this line still reads `Error::Io(io::Error::from(err)).with_path(&self.path)`. With `follow_links(true)` in the parallel walker, a dangling symlink makes `DirEntry::metadata()` fail. `err.depth()` then returns `Some(n)` on Unix and `None` on Windows. A depth that only shows up on some platforms is worse than none.
- `crates/ignore/src/walk.rs:2024`: `is_same_file_system` builds `Error::Io(err).with_path(path)` with no depth. Its only caller, `walk.rs:1665`, has `work.dent.depth()` in hand, so passing the depth in (or adding `.with_depth` at the caller) covers it.
- `crates/ignore/src/walk.rs:1379`: when `device_num` fails on a root path, the error has no depth, though a root is always depth 0.

The body says "in more cases where we know the appropriate depth." It doesn't say which cases were left out on purpose, and the first one above certainly wasn't.

**2. Depth gets added twice in `from_entry` and `from_entry_os`.**
At `crates/ignore/src/walk.rs:331-332` and `walk.rs:344-345` the error is already wrapped as `Error::WithDepth { depth, err: Box::new(err) }`. The PR now also calls `.with_depth(depth)` inside it, which produces `WithDepth{ WithPath{ WithDepth{ Io } } }` with the same depth twice. `Error::depth()` (`lib.rs:252-258`) only returns the outer value, so the inner wrap does nothing except add an allocation and clutter `{:?}` output. The fix is to revert those two lines to `Error::Io(err).with_path(ent.path())`, since the outer wrap already supplies the depth. If you'd rather match the repo's `WithPath{WithDepth}` order, keep the new inner call and drop the outer `Error::WithDepth { .. }` instead.

**3. No tests.**
Nothing in `walk.rs`'s test module checks `Error::depth()` on any of these paths, so reverting any of the seven hunks would leave the suite green. One Unix test would cover the most common path. Point a symlink at a missing target one level down, run the parallel walker (`walk_collect_entries_parallel`-style, `walk.rs:2119`) with `follow_links(true)`, and assert `err.depth() == Some(1)`. That goes through `DirEntryRaw::from_path` at `walk.rs:394`/`413`. The serial walker doesn't count here, because walkdir already attaches depth to its own errors.

### Nit

**4. The body gives no reason for the change.**
It's one sentence, with no linked issue and no caller that needs these depths. A sentence on which consumer reads `Error::depth()` for these errors (for example, a custom visitor deciding whether to skip) would tell the maintainer why this is worth carrying.

I found no AI-policy problem. The commit is authored by tmccombs, and the short body doesn't read as machine-written.

Lean: -2 lines possible (finding 2).
