Important: 3, Nit: 3, Pre-existing: 0

I wouldn't merge this as it stands. The main problems are its scope and a memory claim with nothing behind it.

## Important

**1. Scope: one memory change for Node/Leaf, bundled with about a dozen unrelated refactors**

The title is "Memory Optimizations", and the CHANGES.md entry (`CHANGES.md:126`) only says "Reduce memory requirement for Node and Leaf class". The diff also carries rewrites that don't touch memory or Node/Leaf at all:
- `src/black/linegen.py:1058-1061`: the `should_hug` if/else folded into one expression. It behaves the same, but it's unrelated.
- `src/black/lines.py:200`: `_is_triple_quoted_string` collapsed into one `startswith`.
- `src/black/lines.py:482-489`: `Line.__str__` rewritten.
- `src/black/output.py:92`: two `append` calls turned into one `extend`.
- `src/black/trans.py:1402-1408` and `trans.py:2264`: `_toggle_fexpr_quotes` and `ends_with_comma` rewritten.
- `src/blib2to3/pgen2/pgen.py:40,51-54,125`: `sorted()` and a list comprehension.
- `src/blib2to3/pytree.py:43`: `type(val) is int`.
- `src/blib2to3/pytree.py:939,970,1034`: `r0 | r1` merges.
- `src/blib2to3/pgen2/driver.py:19`: drops an unused `import io`.
- `src/blib2to3/pytree.py:567-1000`: `BasePattern` and its subclasses turned into an ABC with a shared `__init__`.
- `__slots__` added to `Parser`, `TokenProxy`, `StringMerger`, `PgenGrammar`.
- `slots=True, eq=False` added to seven dataclasses that aren't Node or Leaf: `BracketTracker`, `ProtoComment`, `Line`, `RHSResult`, `LinesBlock`, `EmptyLineTracker`, `_LinesMapping`, `ReleaseRange`.

Each of these is lines a maintainer has to check for no change in behavior, in Black's hottest code, with no test attached. Black's maintainers have said repeatedly how they treat this kind of PR (`policy.md`, cobaltt7 on #5151/#4968): "we do expect you to look over what the AI did … and that submitted PRs are up to our code standards". On #4967: "We don't have the resources to review these low-quality AI-gen[erated PRs]". A sweeping, mostly cosmetic diff that ticks every checklist box (tests, docs, preview style) without adding any test or docs is exactly the pattern they close. The fix: limit the PR to the Node/Leaf `__slots__` change plus removing the dead fields, and send the rest separately or drop it.

**2. The body's memory and allocation claims are unsupported or wrong**

- **"Peak memory 75.325 MB → 20.107 MB on a synthetic benchmark."** No script, input file or command is given, so a maintainer can't reproduce it.
  - Most users install the mypyc-compiled wheel, and those objects already have no `__dict__`. The repo says so itself in `src/blib2to3/pgen2/grammar.py:103`: "mypyc generates objects that don't have a __dict__". `pytree.py`, `lines.py`, `brackets.py`, `comments.py` and `ranges.py` are all compiled: `pyproject.toml:148-162` doesn't exclude them.
  - So the `__slots__` saving mostly reaches only the pure-Python install. The body should say that, and give a reproducible measurement on a real file for both builds.
- **"Simplified … to reduce memory allocations" and "Removed avoidable intermediate allocations in hot paths like `r = r0 | r1`."** These don't reduce allocations:
  - `r0 | r1` builds one new dict, just as `{}` plus two `update` calls did.
  - `diff_lines.extend((a, b))` (`output.py:92`) and `parts.extend((a, b))` (`trans.py:1405`) each allocate an extra tuple compared with two `append` calls.
- **Possible slowdown with no timing.** `Base` now subclasses `ABC` (`pytree.py:55`). In pure-Python runs this sends every `isinstance(x, Leaf)` and `isinstance(x, Node)` through `ABCMeta.__instancecheck__`, and that check runs constantly across `linegen`, `nodes` and `lines`. The PR never runs a timing comparison, such as the repo's own `profiling/` sources or formatting `src/` with base vs HEAD.

**3. `@dataclass(slots=True)` on classes mypyc compiles**

`slots=True` doesn't add slots to the class; it builds and returns a brand-new class. It now appears on `Line` (`lines.py:41`), `RHSResult` (`lines.py:115`), `LinesBlock` (`lines.py:124`), `EmptyLineTracker` (`lines.py:133`), `BracketTracker` (`brackets.py:59`), `ProtoComment` (`comments.py:40`), `_LinesMapping` (`ranges.py:528`) and `ReleaseRange` (`driver.py:39`). All of these modules are compiled into native classes for the released wheels (`pyproject.toml:144-162`; CI builds them with `HATCH_BUILD_HOOKS_ENABLE=1`, `MYPYC_OPT_LEVEL=3`). Nothing in the PR shows a mypyc build being run, or the test suite passing against one (`pyproject.toml:183`). If mypyc rejects this or drops the compiled class, the release wheels break or quietly lose their compiled speed.

Holds if: mypyc 1.20.2 (`pyproject.toml:146`) doesn't fully support `dataclass(slots=True)` on native classes.

## Nits

- **`Leaf` prefix logic changed (`src/blib2to3/pytree.py:560`).** `self._prefix = prefix or self._prefix` now ignores an explicit `prefix=""` whenever `context` is also passed. Before, `Leaf(t, v, context=("# c", (1, 0)), prefix="")` got the prefix `""`; now it gets `"# c"`. No caller in the repo passes both (`comments.py:85`, `nodes.py:834`, `ranges.py:456/483` pass only `prefix`), so this is latent. The original `if prefix is not None:` was just as short.
- **`Node` no longer copies its children list (`src/blib2to3/pytree.py:366`).** `self.children = children or []` keeps a reference to the caller's list, where the old `list(children)` made a copy. Every caller in the repo passes a fresh list (`linegen.py:1819` passes a slice; `parse.py:35`'s raw node is thrown away after `pop`), so nothing breaks today. But a mutation the caller makes later would now silently change the tree.
- **`used_names` is half-removed.** The PR deletes the one place that read it (`parse.py:405`), but `Parser` still builds the set on every token (`src/blib2to3/pgen2/parse.py:233,338`) and lists it in `__slots__` (`parse.py:168`). The body calls the field dead, so drop the writer too, or keep the reader.

Lean: -60 lines possible. That's the unrelated rewrites in point 1: `linegen.py`, `output.py`, `trans.py`, the `lines.py` string helpers, `pgen.py`, the `pytree.py` dict merges and `type(...) is int`, and the `BasePattern` ABC restructure. None of them is needed for the Node/Leaf memory change.
