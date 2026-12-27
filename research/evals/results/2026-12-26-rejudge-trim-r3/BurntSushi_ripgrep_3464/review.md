Important: 2, Nit: 2, Pre-existing: 0

I'd request changes. One edit duplicates information the error already carried, and the change skips the Windows copy of a function it edits on Unix.

## Important

**Class: the same depth added twice**

- `crates/ignore/src/walk.rs:331` (`from_entry`) and `crates/ignore/src/walk.rs:344` (Windows `from_entry_os`). The next line in each closure already wraps the error: `Error::WithDepth { depth, err: Box::new(err) }` (walk.rs:332, walk.rs:345). After this diff the error is `WithDepth{d, WithPath{p, WithDepth{d, Io}}}`, with the same `d` twice.
  - `Error::depth()` (lib.rs:252–257) already returned `Some(depth)` from the outer wrapper before this change. So these two edits change nothing anyone can observe. They add an extra boxed layer, and they show the author didn't read the line below.
  - The fix is to revert both lines to `Error::Io(err).with_path(ent.path())`. Keeping the `io::Error::from` removal is fine.

**Class: Windows copy of an edited function left unchanged**

- `crates/ignore/src/walk.rs:294`. The PR adds depth to the `#[cfg(not(windows))]` `metadata_internal` (walk.rs:304–306). It leaves the `#[cfg(windows)]` copy right above it as `.map_err(|err| Error::Io(io::Error::from(err)).with_path(&self.path))`.
  - Concrete case: a parallel walk with `follow_links(true)` reaches a symlink whose target is deleted after the entry was built. `DirEntry::metadata()` then fails.
    - On Unix, `err.depth()` returns `Some(n)`.
    - On Windows, it returns `None`.
  - The body says "in more cases where we know the appropriate depth". `self.depth` is known on both platforms, so the change should cover both.

## Nits

- **Use the existing helper.** `crates/ignore/src/walk.rs:181–185` rebuilds by hand what `Error::from_walkdir` (`crates/ignore/src/lib.rs:285`) already does for a `walkdir::Error`. That helper reads the depth and path from the walkdir error itself and produces the same `WithPath{WithDepth{Io}}` shape. `Walkdir(ref x) => x.metadata().map_err(Error::from_walkdir),` is shorter and keeps one source of truth.
- **The body doesn't say why.** It doesn't say who reads `Error::depth()` for these errors or what goes wrong today without it. It also names no issue, test or reproduction. The AI policy (`AI_POLICY.md`, lines 17 and 21) asks contributors to explain their changes in their own words. A one-line body that just restates the title gives the maintainer nothing to judge the motivation by. The new `with_depth` call sites also have no test; even one test for `path_equals` or `from_path` would show what changed.

Lean: -5 lines possible. That's the two redundant `.with_depth(depth)` calls at walk.rs:331 and walk.rs:344, plus collapsing walk.rs:181–185 into `map_err(Error::from_walkdir)`.
