Important: 2, Nit: 4, Pre-existing: 0

### Important

**1. The diff carries many refactors that have nothing to do with memory, so it isn't one concern.**
The PR's subject is "Reduce memory requirement for Node and Leaf class" (CHANGES.md:126). But much of the diff rewrites code that neither Node nor Leaf uses and that saves no memory:
- `src/black/linegen.py:1057-1062` turns the `should_hug` if/else into a negated assignment.
- `src/black/output.py:92` replaces two `append` calls with `extend((...))`. `output.py` isn't even compiled (pyproject.toml:154 lists it as "Not performance sensitive").
- `src/black/trans.py:1402-1408` changes `_toggle_fexpr_quotes` from two `append` calls to `extend`.
- `src/black/trans.py:2264` collapses `ends_with_comma` into one line.
- `src/blib2to3/pgen2/pgen.py:40, 51-54, 125` swaps in `sorted()`, rewrites a loop as a comprehension and renames `next` to `next_`. All of this runs only when the grammar is generated.
- `src/black/lines.py:200` merges `_is_triple_quoted_string` into one line.
- `src/black/lines.py:482-489` rewrites `Line.__str__`.
- `src/blib2to3/pytree.py:43` changes `type(val) == int` to `is int`.
- `src/blib2to3/pytree.py:622` collapses the `r` setup into a ternary.
- `src/blib2to3/pytree.py:923, 970, 1034` replace the three `r = {}; r.update(...)` blocks with `r0 | r1`. That is still one new dict per match, so item 4 of the body ("removed avoidable intermediate allocations") isn't true either.
- `src/blib2to3/pgen2/driver.py:19` removes `import io`.
- `src/blib2to3/pytree.py:345, 587` make `Base` and `BasePattern` subclasses of `ABC`.

Each change is harmless on its own. Together they make a memory PR touch 11 files that a reviewer has to check line by line for behavior drift. Black's maintainers have pushed back on exactly this pattern: #4968 and #5151 say "we do expect you to look over what the AI did … and that submitted PRs are up to our code standards". I'd ask for the `__slots__`/dead-field change alone, with the cleanups dropped or sent as separate PRs.

**2. The headline number "75.325 MB → 20.107 MB" can't be reproduced, and two parts of the change cut against it.**
- **No way to rerun it.** The body names no benchmark script, input file or Python build. For a PR whose only justification is performance, a maintainer will ask for exactly that.
- **Shipped wheels may not benefit.** The released wheels compile `blib2to3/pytree.py`, `lines.py`, `brackets.py` and the rest with mypyc (pyproject.toml:144-162). The repo itself notes that "mypyc generates objects that don't have a `__dict__`" (`src/blib2to3/pgen2/grammar.py:103`). So in the build most users run, compiled Node/Leaf objects already lack a per-instance dict. Adding `__slots__` mostly helps pure-Python installs. The body should say which build was measured and what the compiled build gains.
- **The ABC change adds cost in pure Python.** `class Base(ABC)` (`src/blib2to3/pytree.py:345`) gives Node and Leaf the `ABCMeta` metaclass. In pure Python, `isinstance(node, Leaf)` with a `Node` argument (the exact type doesn't match) now goes through `ABCMeta.__instancecheck__` instead of the built-in check. That call runs constantly in linegen and nodes.py. It saves no memory, so it works against the PR's stated goal and should be dropped or measured.

### Nits

- **Explicit empty prefix is now ignored.** `src/blib2to3/pytree.py:560`: `self._prefix = prefix or self._prefix` changes behavior. `Leaf(t, v, context=("# c\n", (1, 0)), prefix="")` used to get prefix `""` and now keeps `"# c\n"`. No in-tree caller passes both (comments.py:85 and nodes.py:834 pass only `prefix=`), but `if prefix is not None:` would keep the old meaning at no extra cost.
- **`used_names` removal is half done.** The body says `used_names` was removed as dead, yet `Parser.used_names` is still created (`src/blib2to3/pgen2/parse.py:233`), still given a slot (parse.py:168), and still gets every NAME token added to it (parse.py:338). Nothing reads it after the deletion at parse.py:405. Either remove it entirely or leave the parser alone.
- **Wrong slot on `TokenProxy`.** `src/blib2to3/pgen2/driver.py:51` declares a `"logger"` slot, but `TokenProxy` never sets `logger`. That attribute belongs to `Driver` (driver.py:123).
- **Body checklist overclaims.** It ticks "Add / update tests" and "Implement any code style changes under the `--preview` style", but the diff adds no tests and has no style change. The contributing guide asks for tests "for any and all changes you make" (the_basics, Testing).

### Lean
- **Empty `__slots__` that do nothing.** `src/black/trans.py:425` (`StringMerger`) and `src/blib2to3/pgen2/pgen.py:15` (`PgenGrammar`) both get `__slots__ = ()`. Their bases (`StringTransformer`, `CustomSplitMapMixin`, `Grammar`) have no `__slots__`, so every instance still has a `__dict__`. These lines can go.
- **Pre-filling the sibling maps does nothing.** `src/blib2to3/pytree.py:429-430` fills both maps with `None` for every child, and the loop right after overwrites every key. Plain `{}` for both, plus the new `if previous is not None` guard, does the same with one pass fewer.
- **Rung 1 (does it need to be in this PR?).** Every unrelated refactor listed under Important #1 is code the change doesn't need.

Lean: -60 lines possible

I wouldn't merge this as is. The core `__slots__` and dead-field removal on Node/Leaf is reasonable, but it needs to stand alone with a benchmark someone can rerun.
