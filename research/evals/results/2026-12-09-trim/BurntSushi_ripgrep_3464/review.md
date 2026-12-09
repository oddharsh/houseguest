The diff is 6 hunks in `crates/ignore/src/walk.rs`. I've traced each one through `Error::depth()` in `lib.rs` and checked the callers. Here's the review.

Important: 1, Nit: 3, Pre-existing: 0

### Important

**Depth is wrapped twice in `from_entry` and `from_entry_os`**

- `crates/ignore/src/walk.rs:331` (`DirEntryRaw::from_entry`)
- `crates/ignore/src/walk.rs:344` (`DirEntryRaw::from_entry_os`)

These two closures already wrapped the error in `Error::WithDepth { depth, err }` on the next line (332 and 345). The PR adds `.with_depth(depth)` inside that wrapper without removing the outer one. For a failing `ent.file_type()` or `ent.metadata()`, the error now nests as `WithDepth{WithPath{WithDepth{Io}}}`, with the same `depth` twice.

`Error::depth()` (`lib.rs:252`) returns the outer `WithDepth` first. These two sites already returned `Some(depth)` on base, so the hunks change no observable result and only add a redundant layer.

Two fixes would work:
- Revert both hunks, keeping only the `io::Error::from(err)` to `err` cleanup if it's wanted.
- Or drop the outer `Error::WithDepth { .. }` lines so each site matches the other 4 hunks.

Either way, the body's claim that depth is added "in more cases" holds for 4 of the 6 hunks, and not for these 2.

### Nits

- **Wrapping order is mixed.** The new hunks put path outside depth (`.with_depth(d).with_path(p)`). That matches `Error::from_walkdir` (`lib.rs:297-303`). The neighbors at `walk.rs:1508` and `walk.rs:1902` do the reverse (`.with_path(p).with_depth(d)`). `depth()` sees through `WithPath`, so both orders work. I'd still match whichever order the maintainer wants for new code.
- **Title.** `feat[ignore]:` isn't the form ripgrep commits use. The house form is a crate prefix like `ignore: add depth to more errors`.
- **Body has no use case or verification.** It never says which consumer needed `Error::depth()` to return `Some` here, or how the result was checked (a test, or a reproduction with an unreadable entry). BurntSushi usually asks why for API-visible behavior, even when the change is small. One sentence on the motivating case, plus a CHANGELOG line if the crate tracks one, would close that gap.

### Checked and fine

- The `.metadata()` sites at `walk.rs:181` and `walk.rs:304`, both `from_path` variants (`walk.rs:394` and `413`), and `path_equals` (`walk.rs:1998`) had no depth on base. On HEAD, `depth()` returns the right value for each.
- Removing `io::Error::from(err)` where `err` is already an `io::Error` is a correct no-op.
- The body is two plain sentences, and nothing in it conflicts with the AI policy in `AI_POLICY.md`.

Would merge once the 2 double-wrapped sites are fixed.

Lean: -4 lines possible (reverting the 2 redundant hunks)

### Teaching note

The lens here is verification over authoring: you ask what shows each hunk earned its place. Two of the six change the error's shape and leave the observable answer the same, and nothing in the PR shows that. A test that calls `Error::depth()` on a forced failure would have passed on base for `from_entry` and failed on base for `from_path`. That's the red-green split the PR needed to tell its useful hunks from the redundant ones.

**To check yourself**

Background: `Error::depth()` (`lib.rs:252-258`) looks through `WithPath` and returns the first `WithDepth` it meets. It doesn't look through `WithLineNumber` or `Partial`.

Where to look: `walk.rs:1506-1509` builds `Error::from(err).with_path(..).with_depth(..)`. Picture a caller that later adds `.with_path(other)` on top, then calls `depth()`.

Suppose someone "fixes" the order inconsistency by having every site in `walk.rs` build `WithLineNumber` outside `WithDepth`. Which sites would start returning `None` from `depth()`, and why?

Hint: start with the order of match arms in `depth()`, and ask which variant it falls through to `_ => None` on.
