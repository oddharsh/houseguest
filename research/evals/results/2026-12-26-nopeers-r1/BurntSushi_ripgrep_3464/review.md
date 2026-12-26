Important: 2, Nit: 2, Pre-existing: 0

**Important**

*Class: the depth gets added to the error twice*

1. `crates/ignore/src/walk.rs:331-332` (`from_entry`) and `crates/ignore/src/walk.rs:344-345` (`from_entry_os`, Windows). Both closures already wrapped the error in an outer `Error::WithDepth { depth, err: Box::new(err) }`, and that wrapper stays. The PR adds `.with_depth(depth)` to the inner error as well. If `ent.file_type()` fails, the error is now `WithDepth{d, WithPath{p, WithDepth{d, Io}}}`, so the same `depth` appears twice. `Error::depth()` (`crates/ignore/src/lib.rs:252-257`) matches `WithDepth { depth, .. } => Some(depth)` on the outermost layer, so these two call sites returned the correct depth before the PR. The change does nothing except add an extra boxed layer. The body says the PR adds depth "in more cases where we know the appropriate depth", but here depth was already reported. Fix: either revert these two hunks, or keep the inner `.with_depth(depth).with_path(..)` and delete the outer `Error::WithDepth` wrapper. The second option matches the `WithPath{WithDepth{Io}}` shape that `Error::from_walkdir` builds (`lib.rs:297-303`).
   Basis: read

*Class: platform inconsistency*

2. `crates/ignore/src/walk.rs:294`. The PR adds depth to the error from the Unix `metadata_internal` (`walk.rs:304-306`, `Error::Io(err).with_depth(self.depth).with_path(&self.path)`). The Windows version two functions above is unchanged: `.map_err(|err| Error::Io(io::Error::from(err)).with_path(&self.path))`. So when `DirEntry::metadata()` fails on a raw entry in the parallel walker, `err.depth()` returns `Some(d)` on Unix and `None` on Windows. The PR does update other Windows paths (`from_path` at `walk.rs:393-394`, `from_entry_os` at `walk.rs:343-345`), so this one looks missed, not left alone on purpose.
   Basis: read

**Nit**

1. `crates/ignore/src/walk.rs:181-185`. `x.metadata()` returns a `walkdir::Error`, and that error already has its own depth. `Error::from_walkdir` (`crates/ignore/src/lib.rs:285`) exists to convert exactly this kind of error: it reads `err.depth()` and the path and builds `WithPath{WithDepth{Io}}`. `Walkdir(ref x) => x.metadata().map_err(Error::from_walkdir)` would reuse that helper and avoid rebuilding the conversion by hand. Basis: read

2. The PR adds no test, and the body gives no motivation. `Error::depth()` is public API, and this PR changes what it returns for several error paths. Yet the body doesn't link an issue, say why a caller needs the depth, or show how the change was checked. Adding a test that makes `from_path` fail (for example, a dangling symlink followed with `follow_links(true)`) and asserts `err.depth() == Some(..)` would back up the claim and would have caught the Windows gap above. Basis: read

Lean: -4 lines possible (the redundant outer `WithDepth` wrappers in `from_entry`/`from_entry_os`, plus the hand-rolled conversion at `walk.rs:181-185`)
