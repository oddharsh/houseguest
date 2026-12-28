Important: 2, Nit: 2, Pre-existing: 0

### Important

**Bug class: depth added inconsistently**

1. **`crates/ignore/src/walk.rs:331` and `crates/ignore/src/walk.rs:344`: the PR wraps these errors in `WithDepth` twice.** In `from_entry` (and `from_entry_os` at 343–346), the new code is:
   ```rust
   let err = Error::Io(err).with_depth(depth).with_path(ent.path());
   Error::WithDepth { depth, err: Box::new(err) }
   ```
   `with_depth` (`crates/ignore/src/lib.rs:269-271`) is just `Error::WithDepth { depth, err: Box::new(self) }`, so the result is `WithDepth{d, WithPath{p, WithDepth{d, Io}}}`. These two sites already had depth before this PR, from the explicit outer wrap. The PR adds a second, identical layer.
   - `Error` is a public enum, so callers who match on its structure see the extra layer.
   - It isn't the shape `from_walkdir` builds for the same kind of error (`lib.rs:297-302`, `WithPath{WithDepth{Io}}`).
   - Fix: drop `.with_depth(depth)` at these two sites. That leaves them unchanged apart from the harmless `io::Error::from` cleanup. The PR's other sites follow the `with_depth(..).with_path(..)` order from `from_walkdir`.

   Basis: read

2. **`crates/ignore/src/walk.rs:294`: the Windows `metadata_internal` arm still drops depth, though the PR changed its Unix twin.** The `#[cfg(not(windows))]` arm at 298-307 now does `Error::Io(err).with_depth(self.depth).with_path(&self.path)`. The `#[cfg(windows)]` arm at 287-295 still does `Error::Io(io::Error::from(err)).with_path(&self.path)`, and `self.depth` is right there.
   - Concrete case: a parallel walk with `follow_links(true)` that hits a dangling symlink, followed by a call to `DirEntry::metadata()`. On Unix, `err.depth()` now returns `Some(d)`. On Windows it returns `None`.
   - The PR says it covers the cases "where we know the appropriate depth", so leaving one cfg arm of the same function out is a platform divergence the PR itself introduces.
   - The neighbouring Windows `from_entry_os` (343-346) already carries depth, so this arm is the odd one out.

   Basis: read

### Nits

1. **`crates/ignore/src/walk.rs:2024`: `is_same_file_system` is another place where depth is known but not attached.** Its only caller, `walk.rs:1665`, passes `work.dent.path()` while `work.dent.depth()` is in hand, and the error goes straight to the visitor at 1669 with no depth. This is the same pattern as `path_equals`, which the PR did fix at 1997-1999. It's worth covering in the same PR, or saying in the body that it's out of scope. Basis: read

2. **`crates/ignore/src/walk.rs:181-185`: there's already a helper for this site.** `x.metadata()` returns a `walkdir::Error`, which already carries both depth and path. `Error::from_walkdir` (`lib.rs:285-305`) builds exactly `WithPath{WithDepth{Io}}` from that error, so `.map_err(Error::from_walkdir)` would replace the hand-built chain and stay in step with how walkdir errors are converted at `walk.rs:1130`. Basis: argued (that walkdir's `DirEntry::metadata` error carries the entry's path and depth comes from walkdir's source, which I didn't open)

### Other notes

- No test checks `Error::depth()` on any of these paths. No repo rule requires one, so I'm not counting it as a finding.
- The PR body is one short sentence in the contributor's own words. Nothing in it conflicts with `AI_POLICY.md`.

I wouldn't merge this as-is: the double wrap and the missing Windows arm both need fixing first.

Lean: -2 lines possible (drop the redundant `.with_depth(depth)` at 331 and 344; using `from_walkdir` at 181-185 would save about 3 more).
