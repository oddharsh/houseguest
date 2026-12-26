Important: 2, Nit: 1, Pre-existing: 0

## Important

### Unix and Windows handle the same error differently

**1. Windows `metadata_internal` still drops the depth.** The Unix version now adds it, so `Error::depth()` returns different values on different platforms.

The Unix version, `crates/ignore/src/walk.rs:304-306`, now reads:
```rust
.map_err(|err| {
    Error::Io(err).with_depth(self.depth).with_path(&self.path)
})
```
Its Windows twin, `crates/ignore/src/walk.rs:294`, was left unchanged:
```rust
.map_err(|err| Error::Io(io::Error::from(err)).with_path(&self.path))
```
Every other `#[cfg(windows)]`/`#[cfg(unix)]` pair the diff touches got both arms updated (`from_entry_os` at :344, `from_path` at :394 and :413).

The case: the parallel walker with `follow_links(true)` builds a `Raw` entry with `follow_link: true`. If that link's target is removed before `DirEntry::metadata()` runs, `fs::metadata` fails:
- On Unix, `err.depth()` returns `Some(depth)`.
- On Windows, `err.depth()` returns `None` for the same input.

The PR's whole point is to make `Error::depth()` available where the depth is known. Here it is known (`self.depth`), and the PR leaves it out on one platform.

Basis: read

### A hunk that does nothing and double-wraps the error

**2. `from_entry` and Windows `from_entry_os` already attached the depth.** The new `.with_depth(depth)` nests a second, identical `WithDepth`.

At `crates/ignore/src/walk.rs:330-333`:
```rust
let ty = ent.file_type().map_err(|err| {
    let err = Error::Io(err).with_depth(depth).with_path(ent.path());
    Error::WithDepth { depth, err: Box::new(err) }
})?;
```
The same pattern appears at `crates/ignore/src/walk.rs:343-346`.

The result is `WithDepth{depth, WithPath{WithDepth{depth, Io}}}`:
- `Error::depth()` (`crates/ignore/src/lib.rs:252-258`) returns the outer depth, so callers see no change.
- `Display` delegates through `WithDepth` (`lib.rs:339`), so the output doesn't change either.

These two hunks change nothing callers can see except one more box. They also suggest the surrounding lines weren't read, since the existing line just below already does what the hunk claims to add.

Fix: keep one wrapper. Either revert the inner `.with_depth(depth)`, or drop the outer `Error::WithDepth { .. }` so the shape matches `from_walkdir` (`WithPath{WithDepth{Io}}`, `lib.rs:297-303`). The `io::Error::from(err)` → `err` cleanup can stay. That's 2–4 fewer lines.

Basis: read

## Nits

**3. There's no test, and the body gives no reason for the change.** No test under `crates/ignore/tests` or in `walk.rs` asserts `Error::depth()` on any of these paths (grep for `depth()`/`WithDepth` in `crates/ignore/tests` finds nothing). So neither finding 1 nor a future regression would be caught.

The body says only "in more cases where we know the appropriate depth." It doesn't name the consumer that needs `depth()` on metadata or `same_file_system` errors, and it links no issue. A sentence on the use case would help the maintainer decide this is worth the API behavior change. It would also help show that a human understands the change, which matters under the AI policy's "human in the loop" rule (`AI_POLICY.md:21`).

Basis: read

Lean: -2 lines possible

Not mergeable yet: finding 1 is a real gap across platforms, and finding 2 should be cleaned up first.
