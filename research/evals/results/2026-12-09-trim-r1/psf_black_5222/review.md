Important: 4, Nit: 4, Pre-existing: 0

I couldn't run anything: Bash was denied, so I ran no tests, mypy, or benchmarks. Every finding below comes from reading the diff, the repo at HEAD, and the policy sources. I wouldn't merge this as it stands.

## Important

### 1. Too many unrelated changes in one PR

The title and CHANGES entry say "Reduce memory requirement for Node and Leaf class". But about half the diff is style rewrites that don't touch memory, spread over 8 files:
- `src/black/linegen.py:1057`: the `should_hug` if/else becomes a single assignment.
- `src/black/output.py:92`: two `append` calls become one `extend`.
- `src/black/trans.py:1402` and `trans.py:2264`: `parts.extend((...))` and the `ends_with_comma` one-liner.
- `src/black/lines.py:200`: `_is_triple_quoted_string` collapsed into one `startswith`.
- `src/black/lines.py:482`: `Line.__str__` rewritten.
- `src/blib2to3/pgen2/pgen.py:40,51,125`: `sorted(...)`, a comprehension, and `next` renamed to `next_`.
- `src/blib2to3/pytree.py`:
  - `type(val) is int` (line 43).
  - `r0 | r1` in three places (lines 939, 970, 1034).
  - The `match()` ternary (line 623).
  - `map(tuple, ...)` (line 815).
  - `update_sibling_maps` rewritten (line 428).
- `src/blib2to3/pgen2/driver.py:19`: unused `import io` dropped.
- `__slots__` on single-instance classes: `Parser` (`parse.py:160`) and `TokenProxy` (`driver.py:51`). There's one of each per parse, so they save nothing measurable.

The body calls several of these "hot path" allocation savings. `r = r0 | r1` allocates the same single dict that `{}` plus `update` did. Each of these lines needs review and adds risk to a change about memory.

Maintainers have already pushed back on this pattern. In #5151 and #4968, cobaltt7 wrote that PRs must be "up to our code standards and in line with the project expectations". Split the memory change (`__slots__` on `Base`/`Node`/`Leaf`/patterns, plus removing `fixers_applied`/`used_names`) from the refactors.

### 2. Making `Base` an ABC slows down Black's most common type check (`src/blib2to3/pytree.py:55`, also `BasePattern` at `pytree.py:567`)

`class Base(ABC)` gives `Node` and `Leaf` the `ABCMeta` metaclass. CPython only takes its fast isinstance path when the class's metaclass is exactly `type`. When the object isn't exactly that class, as in `isinstance(leaf, Node)`, the call now goes through `ABCMeta.__instancecheck__`. That's a Python-level function in `abc.py`, so each such check costs an extra Python call plus a cache lookup.

`src/black` has 75 `isinstance(..., Leaf|Node)` calls, most of them in `linegen.py`, `lines.py`, `nodes.py` and `comments.py` and run once per leaf. So pure-Python installs get slower in exchange for nothing:
- The ABC adds no memory savings; the `__slots__` alone do that.
- The old `assert cls is not Base` already blocked direct instantiation.

`BasePattern(ABC)` has no abstract methods at all. Keep plain `class Base:` and `class BasePattern:`. If the ABC is wanted, it needs its own PR with timing numbers.

### 3. The 75 MB → 20 MB figure can't be reproduced, and the shipped wheels are compiled

The body says "Measured on a synthetic benchmark: peak memory 75.325 MB → 20.107 MB". It gives no script, input, Python version, or build type.
- Released wheels are mypyc-compiled (`pyproject.toml:144-193`, with `HATCH_BUILD_HOOKS_ENABLE = "1"` for cibuildwheel). `pytree.py`, `lines.py` and `brackets.py` aren't in the exclude list.
- The repo itself says compiled objects have no `__dict__` (`src/blib2to3/pgen2/grammar.py:103`: "mypyc generates objects that don't have a __dict__"). So most of the claimed savings only apply to pure-Python installs.

The changelog entry (`CHANGES.md:126`) promises users a memory reduction that most of them won't get. The repo already has benchmark inputs in `profiling/` (`dict_huge.py`, `mix_huge.py`, …). The body should give before/after for compiled and pure-Python builds on those inputs, and report wall time too, given finding 2.

### 4. The PR template checklist is ticked for work that wasn't done (`pr-body.md:35-36`)

"Add / update tests" and "Add new / update outdated documentation" are both ticked, but the diff touches no test or docs file. The contributing guide (`the_basics.html`) says "Please add tests for any and all changes you make."

This PR changes `Node.__init__` and `Leaf.__init__` signatures (drops `context=` and `fixers_applied=`; `Node`'s third positional argument changes from `context` to `prefix`). It also changes `Leaf`'s prefix precedence (see Nit 1) and `Node`'s children-list ownership. At minimum, untick the boxes or say what verified the change, e.g. that `tox -e py` passed. Given the maintainers' AI comments in `policy.md`, a false checklist is the kind of thing they close PRs over.

## Nits

1. **`Leaf` prefix precedence changed** (`src/blib2to3/pytree.py:560`). Before, an explicit `prefix=""` overrode the context's prefix; now `prefix or self._prefix` keeps the context's prefix. No current caller passes both (checked every `Leaf(..., prefix=...)` in `src`). Use `if prefix is not None: self._prefix = prefix` as before.
2. **`Node` no longer copies its children list** (`pytree.py:366` via `Node.__init__`). `children or []` replaces `list(children)`, so `Node` now keeps the caller's list itself. No current caller reuses the list after passing it (`linegen.py:1819` passes a fresh slice, `parse.py:35` passes a raw node being popped). Still, a caller that later mutates its list would now corrupt the tree without any error.
3. **`Line.__str__` copies the leaf list** (`src/black/lines.py:482`). `self.leaves[1:]` makes a full list copy that the old `iter` and `next` avoided. `str(line)` runs very often, so this goes against the PR's own goal.
4. **Misleading comment in `update_sibling_maps`** (`pytree.py:441`). `# if self.children is empty!` sits on a guard whose body runs when children is non-empty. The prefill-then-`copy()` also builds two dicts only to overwrite every entry.

## Lean

- `__slots__ = ()` on `PgenGrammar` (`pgen.py:15`) and `StringMerger` (`trans.py:425`) does nothing. Their bases (`Grammar`, `StringTransformer(ABC)`, `CustomSplitMapMixin`) have no `__slots__`, so instances still get a `__dict__`. `grammar.dump` actually relies on that `__dict__`. Drop both: -4 lines.
- `Parser.used_names` (`parse.py:168,233,338`) is still filled on every token, but after this PR nothing reads it. If dead fields are going, remove it too: -3 lines.
- The `TokenProxy` slot `"logger"` (`driver.py:51`) is never assigned anywhere.
- Every rewrite listed in finding 1 can be dropped from this PR.

Lean: -60 lines possible
