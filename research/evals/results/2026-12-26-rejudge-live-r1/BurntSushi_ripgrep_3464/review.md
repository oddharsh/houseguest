Important: 3, Nit: 1, Pre-existing: 0

I'd request changes. The idea is fine, but two of the six hunks add nothing, one platform arm was skipped, and nothing tests the claim.

### Important

**1. Two hunks add depth to errors that already have it: `crates/ignore/src/walk.rs:331` and `walk.rs:344`**

- In `from_entry` (line 331) and the Windows `from_entry_os` (line 344), the error was already wrapped as `Error::WithDepth { depth, err: Box::new(err) }` on the next line (332 / 345), before this PR.
- The PR adds `.with_depth(depth)` inside that wrap. The result is `WithDepth{d, WithPath{p, WithDepth{d, Io}}}`.
- `Error::depth()` (`crates/ignore/src/lib.rs:252-258`) returns at the outer `WithDepth`. So for a failing `ent.file_type()` or `ent.metadata()`, `err.depth()` returns `Some(depth)` both before and after this change. The only effect is one more layer of boxing.
- These hunks don't do what the body says ("more cases"), which suggests nobody checked them.
- Fix: in each closure, either drop the new `.with_depth(depth)` or drop the now-redundant outer `Error::WithDepth { .. }` line. Removing the outer wrap deletes lines and matches the other new call sites.

**2. The Windows `metadata_internal` arm was skipped: `crates/ignore/src/walk.rs:294`**

- The `#[cfg(not(windows))]` arm (line 304-306) now attaches `self.depth`.
- The `#[cfg(windows)]` arm at line 294 still does `Error::Io(io::Error::from(err)).with_path(&self.path)`, with no depth.
- Concrete case: a parallel walk with `follow_links(true)` reaches a symlink whose `fs::metadata` fails when `DirEntry::metadata()` is called. On Linux/macOS, `err.depth()` is `Some(n)`. On Windows it is `None`.
- Every other cfg pair in this diff (`from_path` at 393/412, `from_entry_os`) was changed on both platforms, so this one stands out.
- Fix: apply the same `.with_depth(self.depth)` at line 294.

**3. No test, so this would not catch a regression or the no-ops above**

- The PR's only claim is that `Error::depth()` now returns `Some` for these paths. No test asserts that for any of them.
- A test that would have caught finding 1: make an unreadable or dangling symlink child, walk it with `WalkBuilder::follow_links(true).build_parallel()`, and assert the yielded error's `depth()` is `Some(1)`. That exercises `from_path` at line 1759.
- The body is a single sentence. It names no issue and no caller that needs the depth, so there is no other evidence the change was checked.

### Nit

- `walk.rs:305`, `331`, `344`: the PR drops the identity `io::Error::from(err)` (the value is already an `io::Error`) in three places. That's an unrelated cleanup mixed into this change, and it's applied unevenly: line 294 still has it. Either do it everywhere or leave it out. (Line 182 converts a `walkdir::Error` and genuinely needs `From`.)

### Policy

The AI policy (`AI_POLICY.md`, linked from `CONTRIBUTING.md`) says: "**Autonomous agents are not allowed to be used for contributing to this project**." The body is short and in plain words, and doesn't read as machine-written, so I'm not raising this as a finding.

Lean: -2 lines possible (remove the redundant outer `Error::WithDepth { .. }` wrap in `from_entry` and the Windows `from_entry_os`, since the chained `.with_depth(depth)` already covers it).
