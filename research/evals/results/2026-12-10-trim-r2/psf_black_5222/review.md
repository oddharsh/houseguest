Important: 2, Nit: 3, Pre-existing: 0

I couldn't run anything (Bash is denied here), so the test suite, mypy and the mypyc build are unverified. Everything below comes from reading the diff, the body and the repo.

## Important

### Unrelated refactors bundled into a memory PR

This is the likeliest reason it gets closed. The body says the PR is about memory in Node and Leaf (#5216), but much of the diff is drive-by rewriting that saves no memory and changes nothing for users:

- `src/black/linegen.py:1057-1062`: `should_hug` if/else folded into one negated expression.
- `src/black/lines.py:200`: `_is_triple_quoted_string`, three branches merged into one `startswith`.
- `src/black/lines.py:481-489`: `Line.__str__` rewritten (iterator replaced by indexing plus `map`).
- `src/black/output.py:92`: two `append` calls replaced by `extend((a, b))`. The same change is at `src/black/trans.py:1402-1405`. Both build an extra tuple, so they allocate more, not less.
- `src/black/trans.py:2264`: `ends_with_comma` boolean folding.
- `src/blib2to3/pgen2/pgen.py:40,51-54,125`: `sorted(...)` and a list comprehension, plus renaming `next` to `next_`.
- `src/blib2to3/pytree.py:43`: `type(val) == int` changed to `is int`.
- `src/blib2to3/pytree.py:925,957,1034`: `r = {}; r.update(r0); r.update(r1)` replaced by `r0 | r1`. The body lists this as "removed avoidable intermediate allocations", but both forms build exactly one new dict.
- `src/blib2to3/pytree.py:55,567`: `Base` and `BasePattern` turned into `ABC` with `@abstractmethod`. This doesn't reduce memory. It also adds the `ABCMeta` metaclass to `Leaf` and `Node`, so every `isinstance(x, Leaf)` on the hot path now goes through `ABCMeta.__instancecheck__` in the pure-Python build.
- `eq=False, repr=False` on `ProtoComment`, `RHSResult`, `LinesBlock`, `EmptyLineTracker`, `_LinesMapping` and `ReleaseRange` (`comments.py:40`, `lines.py:496,507,547`, `ranges.py:528`, `driver.py:39`). Neither flag affects instance size. `repr=False` just removes the debug repr.

The maintainers' published stance (`policy.md`: cobaltt7 on #5151/#4968 and ichard26 on #5088/#5089) is that PRs must be reviewed by the author and meet project standards. A sweep like this is the pattern they push back on. It should be split: the Node/Leaf slots and dead-field removal in one PR, and each other refactor dropped or sent on its own.

### The body's performance and checklist claims aren't backed up

- "Measured on a synthetic benchmark: peak memory 75.325 MB → 20.107 MB" comes with no script, no input and no build type.
  - Released wheels are compiled with mypyc. See `pyproject.toml:144-162`: `src/blib2to3/pytree.py` and `src/black/lines.py` are not in the exclude list, and `pyproject.toml:189-191` sets `HATCH_BUILD_HOOKS_ENABLE=1` for cibuildwheel.
  - mypyc native classes already have no per-instance `__dict__`, so the `__slots__` part of the saving should mostly apply to the pure-Python build. The shipped wheels would mainly gain from the dropped `fixers_applied`/`used_names` fields.
  - A maintainer will want a reproducible measurement on both builds before accepting a ~3.7× claim.
- The body says `used_names` was removed as "never read anywhere". But `Parser` still allocates and fills it on every NAME token (`src/blib2to3/pgen2/parse.py:233`, `:338`) and the PR adds it to `Parser.__slots__` (`parse.py:168`). Only the hand-off to `rootnode` was removed (old `parse.py:395`). So the dead work is still there.
- The checklist ticks "Add / update tests" and "Add new / update outdated documentation", but the diff touches no tests or docs.

## Nits

- `src/blib2to3/pgen2/driver.py:51`: the `TokenProxy.__slots__` includes `"logger"`, but `TokenProxy` never sets `self.logger`. The only `self.logger` assignment is in `Driver.__init__` at `driver.py:123`.
- These `__slots__` declarations do nothing:
  - `src/black/trans.py:425`: `StringMerger.__slots__ = ()`, because its base `StringTransformer` (`trans.py:209`) has no `__slots__`, so instances still get a `__dict__`.
  - `src/blib2to3/pgen2/pgen.py:15`: `PgenGrammar.__slots__ = ()`, for the same reason (`grammar.Grammar` has none, and `grammar.py:106` relies on `__dict__` for pickling).
- `src/blib2to3/pytree.py:428-429`: `update_sibling_maps` now pre-fills both dicts with `None` for every child and then overwrites every entry in the loop. That's an extra pass and an extra full-size dict copy, in a PR whose goal is fewer allocations. A guard on the trailing `next_sibling_map[id(previous)] = None` alone covers the empty-children case.

Lean: about -70 lines possible. Most of that is reverting the unrelated refactors and the dataclass `eq`/`repr` flags. The rest is the no-op `__slots__`, the unused `logger` slot and the leftover `Parser.used_names` (`parse.py:168,233,338`).

I would not merge this as it stands. I'd ask for it to be narrowed to the Node/Leaf memory change, with a benchmark someone else can rerun.
