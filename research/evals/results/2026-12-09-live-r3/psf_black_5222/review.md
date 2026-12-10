Important: 4, Nit: 3, Pre-existing: 0

## Important

**1. The 75 MB → 20 MB memory claim has no benchmark behind it, and the checklist claims tests and docs that the diff doesn't include.**
- `pr-body.md:16` says "Measured on a synthetic benchmark: peak memory 75.325 MB → 20.107 MB". There is no script, no input file, no Python version, and no statement of which build was measured.
- The build matters. `src/blib2to3/pytree.py` is not in the mypyc `exclude` list (`pyproject.toml:148-162`), so the PyPI wheels compile `Node` and `Leaf` with mypyc. As far as I know, mypyc's native classes already store attributes without a `__dict__`. If so, the drop from adding `__slots__` would show up only in the pure-Python build. Either way, the body has to name the build and include the script.
- The body ticks "Add / update tests" and "Add new / update outdated documentation". The diff touches no tests and no docs. `the_basics.html` says: "Please add tests for any and all changes you make."

**2. Most of this diff has nothing to do with memory, and it reads as unreviewed tool output.**
- Maintainers have already closed this kind of PR. In #5089 they wrote "This contribution is frivolous. Please do not file slop PRs using automated tooling." In #5151 and #4968 they said they "expect you to look over what the AI did".
- These changes are unrelated to Node/Leaf memory and belong in a separate PR, or nowhere:
  - `linegen.py:1057` (`should_hug` rewritten as one expression)
  - `lines.py:200` (`_is_triple_quoted_string`)
  - `output.py:92` (`append` ×2 → `extend`)
  - `trans.py:1402` and `trans.py:2264`
  - `pgen.py:40`, `pgen.py:51`, `pgen.py:125` (`sorted`, list comprehension)
  - `pytree.py:43` (`type(val) is int`)
  - `pytree.py:625` (`match()` ternary)
  - `driver.py:19` (unused `import io`)
- `eq=False` / `repr=False` save no memory. `eq=False` was added to `brackets.py:59`, `comments.py:40`, `lines.py:41`, `lines.py:116`, `lines.py:127`, `lines.py:547`, `ranges.py:528` and `driver.py:39`. `repr=False` also takes away the debugging repr of `ProtoComment`, `RHSResult`, `LinesBlock`, `EmptyLineTracker`, `_LinesMapping` and `ReleaseRange`. Neither change is mentioned in the body.
- Body item 4 is wrong. It says `r = r0 | r1` "removed avoidable intermediate allocations", but `r0 | r1` builds a new dict just like `r = {}; r.update(...)` did (`pytree.py:923`, `pytree.py:970`, `pytree.py:1034`). Nothing was saved.

**3. The CHANGES.md entry breaks the changelog rule.**
- `CHANGES.md:126` reads "Reduce memory requirement for Node and Leaf class (#5222)".
- `the_basics.html` (News / Changelog Requirement) says: "should accurately describe the user-facing change. Avoid referencing Black internals or the implementation details of the change."
- `Node` and `Leaf` are blib2to3 internals. Every neighbouring entry (lines 101-130) describes the effect a user sees, not the internal classes.

**4. The body says `used_names` was "removed" and "never read anywhere", but only half of it was removed.**
- The diff drops the hand-off at `parse.py:405` (`self.rootnode.used_names = ...`).
- The parser still allocates the set (`parse.py:233`), keeps a slot for it (`parse.py:168`), and adds a name to it for every NAME token (`parse.py:338`).
- After this PR nothing reads that set, so the parser does the work every parse and then throws the result away. That is the "dead field" the body claims to remove. Fix: delete all three lines.

## Nit

1. **`update_sibling_maps` (`pytree.py:428-440`) builds two dicts it then overwrites.**
   - The dict comprehension pre-fills both maps with `None` and `.copy()` duplicates it, but the loop overwrites every key anyway. The old `{}` start did the same job without those extra allocations.
   - The comment `# if self.children is empty!` describes the opposite of the guard `if previous is not None` beside it.

2. **`Line.__str__` (`lines.py:484`) now copies the list on every call.** `self.leaves[1:]` allocates a new list each time, where the old `iter()`/`next()` did not. That works against the PR's stated goal. `itertools.islice(self.leaves, 1, None)` avoids the copy, and `itertools` is already imported there.

3. **`Base.__init__` (`pytree.py:366`) no longer copies `children`.**
   - `children or []` replaces the old `list(children)` in `Node`. A non-empty list passed in is now shared with the caller, while an empty one is swapped for a fresh list. So `Node(t, lst)` aliases `lst` in one case and not the other.
   - The current callers I checked pass fresh lists, so nothing breaks today. It is still an unannounced change to the contract.

## Lean
- `__slots__ = ()` on `StringMerger` (`trans.py:425`) and `PgenGrammar` (`pgen.py:15`) does nothing. Their parents (`StringTransformer`, `CustomSplitMapMixin`, `grammar.Grammar` at `grammar.py:31`) have no `__slots__`, so instances still get a `__dict__`.
- `__slots__` on `Parser` (`parse.py:160-169`) and `TokenProxy` (`driver.py:51`) saves a few hundred bytes per parse, because there is one instance of each per file. It is a list to keep in sync for no measurable gain.
- The `_prefix` handling in `Leaf.__init__` (`pytree.py:555-560`) now spends four lines on what `if prefix is not None: self._prefix = prefix` did in one. It also quietly changes `prefix=""` from "override with an empty prefix" to "ignore". No current caller passes that, but the old form was clearer.

Lean: -20 lines possible

I would not merge this as is. I'd ask for a PR that contains only the Node/Leaf `__slots__` change, a reproducible benchmark that names the build it measured, and a user-facing changelog line.
