Important: 2, Nit: 4, Pre-existing: 1

I wouldn't merge this as it stands. I read the diff, the body and the repo. I couldn't run anything (Bash was denied in this session), so I haven't checked mypy, the mypyc build or the tests.

## Important

**1. The headline claim can't be reproduced and probably doesn't apply to the shipped build**
- **What the body claims:** `pr-body.md:16` says "Measured on a synthetic benchmark: peak memory 75.325 MB → 20.107 MB." It doesn't give the benchmark, the input file, the command, or whether Black was installed compiled or as pure Python. Every recent Performance entry in `CHANGES.md` (#5163–#5232) names the input shape it speeds up. This one (`CHANGES.md:126`) says only "Reduce memory requirement for Node and Leaf class".
- **Why it likely doesn't apply:** `pyproject.toml:144-162` compiles `src/blib2to3/pytree.py`, `pgen2/parse.py`, `pgen2/driver.py` and `src/black/lines.py` with mypyc; only `output.py`, `concurrency.py`, `files.py`, `report.py`, `debug.py` and `__main__.py` are excluded. The release wheels from `pypi_upload.yml` are built that way. mypyc native classes already store attributes in a fixed struct with no per-instance `__dict__`, so the `__slots__` on `Base`/`Node`/`Leaf` (`pytree.py:65,241,445`) mostly help pure-Python installs. The body never says that.
- **Policy context:** maintainers have said that "we do expect you to look over what the AI did" and that PRs must be "up to our code standards" (cobaltt7 on #5151 and #4968, in `policy.md`). An unreproducible 3.7× number is exactly what they'd ask about.
- **What would fix it:** the benchmark script and input, before/after numbers for both a mypyc build and a pure-Python build, and a changelog line naming the case that improves.

**2. Many unrelated refactors, plus an ABC change, ride along in a "memory" PR**

None of these lines affect per-instance memory. Each one is behavior-neutral churn that a reviewer still has to check in hot formatting code:
- `src/black/linegen.py:1057-1061`: the `should_hug` if/else rewritten as one expression.
- `src/black/lines.py:200`: `_is_triple_quoted_string` collapsed into one `startswith`.
- `src/black/output.py:92`: two `append` calls turned into `extend((…))`. This file is excluded from mypyc as "not performance sensitive" (`pyproject.toml:151-154`).
- `src/black/trans.py:1402-1408`: `append` turned into `extend` in `_toggle_fexpr_quotes`.
- `src/black/trans.py:2264`: `ends_with_comma` rewrite.
- `src/blib2to3/pgen2/pgen.py:40,51-54,125`: `sorted()` and a list comprehension. This is grammar generation, which runs once.
- `src/blib2to3/pytree.py:43`: `type(val) == int` changed to `is int`.
- `src/blib2to3/pytree.py:623`: ternary rewrite in `BasePattern.match`.
- `src/blib2to3/pytree.py:55,567`: `Base` and `BasePattern` now inherit from `ABC`. That gives `Node`/`Leaf` the `ABCMeta` metaclass. In pure Python, every `isinstance(x, Leaf)` call where `x` is a `Node` (for example `LeafPattern.match`, `pytree.py:682`, and the many `isinstance(…, Leaf)` checks in `linegen.py`/`nodes.py`) now goes through `ABCMeta.__instancecheck__` instead of a plain type check. That's added work in a PR about speed and memory. `trans.py:238-239` also warns that "mypyc breaks when used with `abc.ABC`" for dataclasses, so this needs a compiled-build check too.
- **What would fix it:** drop these hunks, or split them into a separate PR.

## Nits
- **`Node` now shares its caller's list (`pytree.py:66`, `:259`):** `Base.__init__` uses `children or []` and `Node` no longer does `list(children)`, so `Node` keeps the caller's list object. Every current caller passes a fresh list (`linegen.py:454,1819`, `nodes.py:1025,1033`, `parsing.py:114`, `convert`, `clone`), so nothing breaks today. But the copy-on-construct contract changed without a comment.
- **Stale docstring (`pytree.py:252-253`):** the `Node.__init__` docstring still says it takes "an optional context keyword argument", but the PR removed that parameter.
- **`eq=False, repr=False` doesn't save memory:** these flags on `ProtoComment`, `RHSResult`, `LinesBlock`, `EmptyLineTracker`, `_LinesMapping` and `ReleaseRange` (`comments.py:40`, `lines.py:496,507,547`, `ranges.py:528`, `driver.py:39`) only remove class-level methods. Instances are no smaller, and the dataclasses lose their debugging `repr`.
- **`Line.__str__` adds a copy (`lines.py:484`):** `self.leaves[1:]` builds a new list on every call, where the old code used an iterator. That contradicts body item 4 ("removed avoidable intermediate allocations").

## Pre-existing
- **`hasattr` check is always true (`comments.py:369-371`, `:800`):** `hasattr(leaf, "fmt_pass_converted_first_leaf")` is true for every `Leaf`. Before this PR it was a class-level default; now `__init__` always sets it. So the check reduces to `leaf.type == STANDALONE_COMMENT`. The PR doesn't change this behavior.

## Lean
- **Pre-filling then overwriting both maps (`pytree.py:429-430`):** `update_sibling_maps` fills both maps with `None` and then overwrites every key. That's two wasted dict builds per call; build the maps empty, as before. The `# if self.children is empty!` comment at `:438` describes the opposite of the guard it sits on.
- **`StringMerger.__slots__ = ()` (`trans.py:425`):** this does nothing because `StringTransformer` has no `__slots__`, so instances still get a `__dict__`. Drop it.
- **`PgenGrammar.__slots__ = ()` (`pgen.py:15`):** same issue, since `Grammar` keeps a `__dict__` (`grammar.py:103-107`). Revert to `pass`.
- **`__slots__` on `Parser` and `TokenProxy` (`parse.py:160-169`, `driver.py:51`):** these are created once per parse, so there's no memory to gain. Drop them.

Lean: -17 lines possible
