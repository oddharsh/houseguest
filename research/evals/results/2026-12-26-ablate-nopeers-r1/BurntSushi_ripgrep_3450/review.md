Important: 2, Nit: 1, Pre-existing: 0

I wouldn't merge this as it stands. The code change itself is harmless: ordering by name is the same with or without the sort. But the body gets the motivation wrong, and the new test checks nothing that wasn't already true at base.

### Important

**Class: the PR body gives a false reason for the change**

1. **`crates/ignore/src/types.rs:367-375`, and `pr-body.md`.** The body says the switch "makes the output reproducible across runs" and "eliminates redundant sorting operations". Both claims are wrong, and the change that does have an effect goes unmentioned.
   - **Output was already reproducible.** At base, `definitions()` ended with `defs.sort_by(|def1, def2| def1.name().cmp(def2.name()));`, which is the line the diff removes. So everything that reads definitions was already in a fixed order. That covers `Types.defs` via `build()` at `types.rs:323` and `rg --type-list` via `crates/core/main.rs:332` (`for def in args.types().definitions()`).
   - **The real effect is elsewhere.** At base, the one place where HashMap order leaked out was `select("all")` / `negate("all")` (`types.rs:382` and `types.rs:396`, `for name in self.types.keys()`). The order of those keys sets the order of `selections`. `matched()` then takes `matches.last()` (`types.rs:285`) to pick which `def` a file is reported under. For example, with `-tall`, a `foo.py` file was credited to `py` or to `python` depending on hash order. The whitelist/ignore verdict didn't change, only which type got the credit.
   - **What the PR needs.** There is no linked issue and no failing case. A maintainer would ask what this fixes. The body should name the `all` selection case, or the PR has no stated reason to exist.

   Basis: read

**Class: the test can't fail when the bug comes back**

2. **`crates/ignore/src/types.rs:583-598`.** `test_deterministic_order` checks that `definitions()` returns names in sorted order. That held at base too, because of the `sort_by` line the diff removes. The test passes before and after the change, so it guards nothing.
   - Its comment ("regardless of HashMap iteration quirks") describes a problem `definitions()` never had.
   - A test that covers the order that actually changed would build with `select("all")` and check which def `matched("x.py", false)` reports, given `py` and `python` both on `*.py` in `types()` at `types.rs:534-535`. That test would turn flaky if the code went back to a `HashMap`.

   Basis: read

### Nit

- **`types.rs:592`:** `let _ = btypes.build().unwrap();` adds nothing to the assertion, because `definitions()` doesn't depend on `build()`. Drop the line, or replace the whole test as described in Important 2. Basis: read

Lean: -1 lines possible
