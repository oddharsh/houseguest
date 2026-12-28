Important: 2, Nit: 3, Pre-existing: 0

I wouldn't merge this as it stands. I couldn't run anything (Bash was denied in this session), so every finding below comes from reading the code. The basis line on each one says which.

## Important

### 1. The headline memory number can't be reproduced, and the `__slots__` part likely does nothing in the builds most users install
- **Body claim:** "Measured on a synthetic benchmark: peak memory 75.325 MB → 20.107 MB". The PR gives no script, no input, no Python version, and doesn't say whether Black was compiled.
- **Why the build matters:** the published wheels are compiled with mypyc.
  - `pyproject.toml:144-162` turns on the mypyc hook.
  - Its `exclude` list leaves out `src/blib2to3/pytree.py`, `src/black/lines.py`, `src/black/brackets.py`, `src/black/comments.py`, `src/black/ranges.py`, `src/black/trans.py` and `src/blib2to3/pgen2/{parse,driver}.py`. So all of them are compiled.
  - `pyproject.toml:189-191` enables the hook for cibuildwheel.
  - mypyc turns these classes into native classes with a fixed C layout and no per-instance `__dict__`. So adding `__slots__` and `@dataclass(slots=True)` to `Base`/`Node`/`Leaf`/`Line`/`BracketTracker`/`RHSResult`/`LinesBlock`/`EmptyLineTracker`/`_LinesMapping`/`ReleaseRange`/`TokenProxy`/`Parser`/the patterns should save nothing there. The 75→20 MB figure is most likely a pure-Python (`pip install -e .`) measurement.
- **What does save memory in both builds:** dropping the per-leaf `fixers_applied[:]` list copy (old `pytree.py` `Leaf.__init__`).
- **Compiled build never tested:** no repo code used `__slots__` or `slots=True` before this PR (the only match is the test fixture `tests/data/cases/fmtskip_class_header.py:5`). Nothing shows this was built with `HATCH_BUILD_HOOKS_ENABLE=1` and run through `pytest -k "not incompatible_with_mypyc"` (`pyproject.toml:183`).
- **What the contributor should do:** add the benchmark script, give numbers for both the compiled and pure-Python builds, and confirm the mypyc build passes.
- Holds if: mypyc 1.20.2 compiles these classes as native classes with no per-instance `__dict__` (and accepts `dataclass(slots=True)`/`__slots__` on them).
- Basis: argued. I inferred mypyc's native-class layout and its handling of `slots=True`; I didn't build or run it.

### 2. Many changes have nothing to do with memory, so the PR does several things at once
The body calls these "avoid allocations". Several actually add one (a tuple), and others are pure style. Each change touches hot formatting code that a reviewer then has to re-check:
- **Behavior-neutral rewrites in the formatter:**
  - `src/black/linegen.py:1057-1061`: the `should_hug` if/else became a negated assignment.
  - `src/black/lines.py:200`: `_is_triple_quoted_string` collapsed into one `startswith`.
  - `src/black/trans.py:2264`: `ends_with_comma` collapsed into one expression.
- **"Allocation" changes that allocate a tuple:**
  - `src/black/output.py:92`: `diff_lines.extend((line + "\n", ...))`.
  - `src/black/trans.py:1405-1408`: `parts.extend((..., ...))`.
- **Style-only changes in the parser generator and pytree:**
  - `src/blib2to3/pgen2/pgen.py:40,125`: `sorted(...)`.
  - `pgen.py:51-54`: list comprehension, with the loop variable renamed `next_`.
  - `src/blib2to3/pytree.py:43`: `type(val) is int`.
  - `pytree.py:623`: ternary for `r`.
  - `pytree.py:939,970,1034`: `r0 | r1` (same number of dicts built).
- **ABC conversion, which saves no memory:** `src/blib2to3/pytree.py:15,55,84-123,567`.
  - `Base(ABC)` and `BasePattern(ABC)` plus `@abstractmethod` change the metaclass of `Node` and `Leaf` to `ABCMeta`.
  - In the pure-Python build, every `isinstance(x, Leaf)` / `isinstance(x, Node)` in the formatter then goes through `ABCMeta.__instancecheck__` instead of the plain type check. That cost lands on exactly the install the memory number was measured on.

The contributing docs ask for "a large change, please open an issue first" and "tests for any and all changes". This bundle should be cut down to the memory change, with the refactors sent as their own PR if they're wanted at all.
- Basis: read for every hunk listed. The `ABCMeta.__instancecheck__` cost is argued (not benchmarked).

## Nits

1. **`used_names` is still collected.** The body says `used_names` was removed as "never read anywhere". But `Parser` still declares it (`src/blib2to3/pgen2/parse.py:168`), initializes it (`:233`) and adds every NAME token to it (`:338`). Only the hand-off to `rootnode` was dropped (old `:395`), so a set nobody reads is still built on every parse. Delete all three. Basis: read.

2. **Changelog wording.** `CHANGES.md:126` says "Reduce memory requirement for Node and Leaf class (#5222)". The contributing basics page says: "Avoid referencing Black internals or the implementation details of the change." Something like "Reduce Black's memory usage when formatting large files" fits. Basis: read.

3. **The body overstates.** It ticks "Add / update tests" but the diff has no test changes. It also says "cuts allocation overhead across the hot formatting path", which is never measured. Basis: read.

## Lean
- Rung 1 (doesn't belong in this PR): all the unrelated hunks in Important #2, about 30 added lines.
- `src/blib2to3/pgen2/driver.py:51`: `"logger"` is in `TokenProxy.__slots__`, but `TokenProxy` never sets `self.logger`. Only `Driver` does, at `:123`.
- `src/blib2to3/pgen2/pgen.py:15`: `PgenGrammar.__slots__ = ()` does nothing. Its parent `Grammar` (`grammar.py:85-98`) has no slots, so instances still get a `__dict__`. `pass` was fine.
- `src/blib2to3/pytree.py:429-430`: `update_sibling_maps` now pre-fills a dict with every child, copies it, and then overwrites every entry. That's two extra full-size allocations in a PR about allocations; the old empty `{}` maps were enough.
- Parser `used_names` (Nit 1): 3 lines.

Lean: -35 lines possible
