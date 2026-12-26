Important: 2, Nit: 5, Pre-existing: 0

### Important

**Scope: unrelated refactors are bundled into a memory PR**

1. The title and changelog say "Reduce memory requirement for Node and Leaf class," but about half the diff is unrelated rewrites that save no memory and only add review surface:
   - `src/black/linegen.py:1057-1062`: the `should_hug` if/else becomes a single negated assignment.
   - `src/black/lines.py:200`: `_is_triple_quoted_string` is folded into one call.
   - `src/black/lines.py:482-489`: `Line.__str__` is rewritten. `self.leaves[1:]` now copies the list, so this adds an allocation, against body item 3.
   - `src/black/output.py:92`: two `append` calls become one `extend`.
   - `src/black/trans.py:1402-1408` (`_toggle_fexpr_quotes`) and `trans.py:2264` (`ends_with_comma`): style changes.
   - `src/blib2to3/pgen2/pgen.py:40,51-54,125`: `sorted(...)`, a list comprehension, and a `next` → `next_` rename.
   - `src/blib2to3/pytree.py:43`: `type(val) == int` → `is`.
   - `src/blib2to3/pytree.py:345,587`: `Base` and `BasePattern` now inherit from `ABC`, replacing the `__new__` guards.
   - `src/blib2to3/pytree.py:623,723,734,760`: `r0 | r1` instead of `update`.
   - `eq=False` / `repr=False` on `BracketTracker`, `ProtoComment`, `Line`, `RHSResult`, `LinesBlock`, `EmptyLineTracker`, `_LinesMapping` and `ReleaseRange`. These flags change behavior (equality becomes identity, and `repr` is lost for debugging) and do nothing for memory.

   The repo's policy comments (policy.md, #5151 and #4968, cobaltt7) ask that AI-assisted PRs be reviewed and kept to project standards. A grab-bag of linter-style rewrites next to an API change in vendored `blib2to3` is what draws "please split this up." Keep the slots / dead-field change, and move the rest to separate PRs or drop it.

**Body claims that can't be checked**

2. `pr-body.md:16` says "peak memory 75.325 MB → 20.107 MB" on a "synthetic benchmark," with no script, input, Python version, or note on whether black was mypyc-compiled.
   - Release wheels are built with mypyc. `pyproject.toml:144-162` compiles every module except a short exclude list, and `src/blib2to3/pytree.py`, `src/black/lines.py` and the parser modules are not on it. In compiled native classes, `Node` and `Leaf` already have no per-instance `__dict__`, so most of the saving can only show up in pure-Python installs.
   - Getting a 3.7× drop in peak memory from `__slots__` plus two removed fields is implausible without a reproducer.
   - The body also ticks "Add / update tests," but the diff adds none.

   A maintainer would ask for the benchmark and for numbers on a compiled build before taking an API change to `Node`/`Leaf`.

   Holds if: mypyc native classes compiled from `pytree.py` don't keep a per-instance `__dict__`. (That's mypyc's documented model, but I couldn't build a wheel offline to confirm it, or to confirm that mypyc 1.20.2 accepts `dataclass(slots=True)` and explicit `__slots__` on these classes.)

### Nits

- **`src/blib2to3/pytree.py:366`: `Node` no longer copies `children`.** The old code did `list(children)`. The new `children or []` keeps the caller's list when it's non-empty, but makes a fresh list when it's empty. Every in-repo caller passes a fresh list or a slice: `parse.py:399`, `linegen.py:1804` (a slice), `nodes.py:1025`. So nothing breaks today, but the node and the caller now share a mutable list. Use `list(children) if children else []` to keep the old contract.
- **`src/blib2to3/pytree.py:560`: `self._prefix = prefix or self._prefix` changes behavior.** Before, `Leaf(t, v, context=("  ", (1, 0)), prefix="")` got prefix `""`. Now it keeps `"  "` from the context. No in-repo caller passes both: `comments.py:85` and `nodes.py:834` pass only `prefix`. Restore `if prefix is not None:`.
- **`src/blib2to3/pytree.py:252-253`: stale docstring.** `Node.__init__` still says it takes "an optional context keyword argument," which the PR removes.
- **`src/blib2to3/pytree.py:345`: `ABC` adds work to `isinstance`.** `isinstance(x, Leaf)` and `isinstance(x, Node)` run all over the formatter. With `ABCMeta` as the metaclass, every check that misses goes through `ABCMeta.__instancecheck__` on an interpreted run. This hurts the pure-Python path the memory claim depends on, and nothing in the PR needs it.
- **`src/blib2to3/pgen2/driver.py:51`: unused slot.** `TokenProxy.__slots__` includes `"logger"`, but `TokenProxy` never sets it. `logger` belongs to `Driver` (line 123).

### Lean

- `src/blib2to3/pgen2/parse.py:168,233,338`: the PR stops attaching `used_names` to the root node, but `Parser` still builds the set and adds every NAME token to it. Nothing reads it now, so remove the slot, the init and the `add`. That is the dead-field cleanup the body claims.
- `src/blib2to3/pgen2/pgen.py:15` (`PgenGrammar.__slots__ = ()`) and `src/black/trans.py:425` (`StringMerger.__slots__ = ()`): both have no effect, because `Grammar` and the `StringMerger` mixins have no `__slots__`, so instances keep a `__dict__` anyway. Drop them.

Lean: -8 lines possible

I wouldn't merge this as it stands. The PR needs to shrink to the Node/Leaf slots and dead-field change, with a reproducible benchmark.
