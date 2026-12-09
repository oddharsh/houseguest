Important: 2, Nit: 6, Pre-existing: 0

### Important

**1. The memory number can't be checked, and the shipped build probably doesn't see it**

- `pr-body.md:16` says "peak memory 75.325 MB → 20.107 MB" on "a synthetic benchmark". There's no script, command, input file, Python version, or run count, and no note on whether Black was compiled with mypyc.
- That last point matters because `pyproject.toml:144-162` compiles `src/blib2to3/pytree.py` and `src/black/lines.py` with mypyc. Mypyc classes have a fixed layout and no per-instance `__dict__`. So `__slots__` on `Node` and `Leaf` (`pytree.py:65,241,445`) likely saves close to nothing in the compiled wheels most users install. The 73% drop would only show up on a pure-Python install, and the body doesn't say which build it measured.
- The same diff also makes the hot classes slower in pure Python. `Base(ABC)` (`pytree.py:345`) gives `Node` and `Leaf` the `ABCMeta` metaclass. Any `isinstance(n, Leaf)` call where `n` is a `Node` now goes through `ABCMeta.__instancecheck__` instead of the default type check, and the visitors in `linegen.py` run that check on every node. A PR sold on resource use needs base-vs-HEAD numbers for time as well as memory, on both builds.
- The maintainers' stated bar (`policy.md`, cobaltt7 on #4968 and #5151) is that submitted PRs are "up to our code standards". A headline number nobody can reproduce falls short of it.

**2. About 12 hunks have nothing to do with memory, and some of them change behavior**

The body frames everything as allocation work. These hunks are behavior or style rewrites a maintainer would ask to drop or split out:

- `src/black/lines.py:70, 114, 123, 132`, `brackets.py:21`, `comments.py:34`, `ranges.py:159`, `driver.py:222`: `eq=False` turns field-wise `==` into identity `==` and makes `Line`, `BracketTracker`, `ProtoComment`, and others hashable. `repr=False` removes the debug repr of `EmptyLineTracker`, `LinesBlock`, `RHSResult`, `ProtoComment`, and `_LinesMapping`. Neither flag saves memory, and the body gives no reason for either. These classes have about one instance per output line, so slots there save next to nothing.
- `pytree.py:345, 586`: `Base` and `BasePattern` become `ABC`s with `@abstractmethod`. That's a design change. The removed `__new__` asserts already blocked direct instantiation.
- Pure refactors with no allocation effect:
  - `linegen.py:1054-1062` (`should_hug`)
  - `lines.py:197-200` (`_is_triple_quoted_string`)
  - `output.py:89` (`diff`, which is excluded from mypyc and runs once per file)
  - `trans.py:2261` (`ends_with_comma`)
  - `pgen.py:40, 125` (`sorted`)
  - `pytree.py:39` (`type(val) is int`)
  - `pytree.py:620` (`r = {} if ...`)
- `pytree.py:426-440`, `update_sibling_maps`: this fixes a real crash. The old code hit `UnboundLocalError` on `_next[id(current)]` when `children` was empty. A bug fix bundled into a memory PR, with no test, is its own PR.

### Nits

1. **`used_names` is still being built.** The body says it removed `used_names` as "never read anywhere". But `parse.py:233` still creates the set, `parse.py:338` still adds every NAME token to it, and `parse.py:168` adds it to `Parser.__slots__`. It's now written and never read: one `set.add` per name token for nothing.
2. **`TokenProxy.__slots__` lists a field nothing sets.** It includes `"logger"` (`driver.py:51`), but `TokenProxy` never assigns it. `logger` belongs to `Driver` (`driver.py:123`).
3. **Two `__slots__ = ()` additions do nothing.** `StringMerger` (`trans.py:425`) and `PgenGrammar` (`pgen.py:15`) inherit from `StringTransformer`, `CustomSplitMapMixin` (`trans.py:209, 345`) and `Grammar` (`grammar.py:31`), none of which define `__slots__`. Instances still get a `__dict__`.
4. **`Leaf.__init__` changes how `prefix` works.** Line 560 now reads `self._prefix = prefix or self._prefix`, where the old code had `if prefix is not None`. `Leaf(t, v, context=("# c", (1, 0)), prefix="")` used to give prefix `""` and now gives `"# c"`. No caller in `src/` passes both today.
5. **`Node` now shares the caller's list.** `Base.__init__` stores `children or []` (`pytree.py:366`) where `Node` used to copy with `list(children)`. Every current caller passes a fresh list (`linegen.py:1819` passes a slice, and `lam_sub` passes the parser's throwaway list), so nothing breaks today. It's still an unstated aliasing change.
6. **`Line.__str__` adds a copy.** `self.leaves[1:]` (`lines.py:101`) copies the leaf list, where the old code used an iterator. That's an extra allocation in a PR about removing them.

Also: the checklist ticks "Add / update tests". No test changed, though the diff removes the `context` and `fixers_applied` parameters and changes `update_sibling_maps` behavior on empty children.

### Lean

- Delete `used_names` from `parse.py:168, 233, 338` (3 lines).
- Drop `__slots__ = ()` plus its blank line from `trans.py:425`, and restore `pass` in `pgen.py:15` (2 lines).
- `update_sibling_maps` can start from `{}` and drop the prefill and `.copy()`, because the loop and the trailing `if` write every key anyway.

Lean: -5 lines possible

I wouldn't merge this as-is. The `__slots__` work on `Node`, `Leaf` and the patterns could land on its own, with a benchmark script and pure-Python vs mypyc numbers. The rest should come out or go to separate PRs.

---

**The lens this used: verification costs more than authoring.** The body hands the reviewer one number with no oracle behind it. The cheapest oracle here is a base-vs-HEAD script run under both the pure-Python and the mypyc builds. Without the mypyc run, a big win and a near-zero win look identical on paper.

**To check yourself**

Background: in CPython, `__slots__` removes the per-instance `__dict__`, which is where most of a small object's memory goes. Mypyc compiles a class into a native C struct, so compiled instances never had that `__dict__`. The setting that decides which world applies is `[tool.hatch.build.targets.wheel.hooks.mypyc]` at `pyproject.toml:144`. Its `exclude` list (lines 148-162) names the files that stay pure Python.

Where to look: check whether `src/blib2to3/pytree.py` is on that exclude list, then think about which build `pip install black` gives most users.

If the contributor reran their benchmark against the published wheel, what would you expect the peak-memory change to be, roughly, and why?

Hint: start with one `Leaf` and ask whether it has a `__dict__` before this PR in each build.
