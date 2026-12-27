Important: 4, Nit: 3, Pre-existing: 0

If I were triaging this on a busy day, I'd ask for changes. The memory numbers have no measurement anyone can rerun, and most of the diff isn't about Node or Leaf memory at all.

## Important

**1. The memory claim has nothing behind it, and probably doesn't apply to the wheels Black ships.**
- The body says "Measured on a synthetic benchmark: peak memory 75.325 MB → 20.107 MB". There's no script, no input file, no Python version, and nothing saying which build was measured.
- The repo has its own inputs under `profiling/` (`mix_huge.py`, `dict_huge.py`, …), and none of them is cited.
- `pyproject.toml:144-162` compiles `src/blib2to3/pytree.py` and `src/black/lines.py` with mypyc. Neither file is in the `exclude` list. mypyc native classes already store fields in fixed slots with no per-instance `__dict__`. So `Base.__slots__`, `Leaf.__slots__` and `@dataclass(slots=True)` on `Line` should save little or nothing on compiled installs.
- A 73% drop is only believable on pure-Python Black. The body should give the command and the input, and show compiled and uncompiled runs side by side.
- Holds if: the 75→20 MB figure came from an uncompiled install.

**2. Most of the diff is unrelated refactoring and should be a separate PR.** None of these reduce Node or Leaf memory:
- `linegen.py:1054-1062`: the `should_hug` if/else is folded into one assignment.
- `lines.py:197-200`: `_is_triple_quoted_string` merges two `startswith` calls.
- `output.py:92`: two `append` calls become `extend((...))`.
- `trans.py:1402-1408`: `parts.extend((…))` in `_toggle_fexpr_quotes`.
- `trans.py:2264`: the `ends_with_comma` fold.
- `pgen.py:40,125`: `sorted(...)` instead of `list(...).sort()`.
- `pgen.py:51-54`: the arcs list comprehension, plus a rename from `next` to `next_`.
- `pytree.py:43`: `type(val) is int`.
- `pytree.py:623`: the ternary for `r`.
- `pytree.py:700`: the lambda removal.
- `driver.py:19`: the `io` import removal.
- `pytree.py:668-677`: the `# type: ignore[unreachable]` moves to a different line.

It also changes dataclass behaviour in ways that have nothing to do with memory:
- `eq=False` and `repr=False` don't save any memory per instance.
- `repr=False` on `ProtoComment` (`comments.py:40`), `RHSResult`, `LinesBlock`, `EmptyLineTracker` (`lines.py:496,507,547`), `_LinesMapping` (`ranges.py:528`) and `ReleaseRange` (`driver.py:39`) turns their debug and assertion output into `<… object at 0x…>`.
- `eq=False` on `Line`, `BracketTracker` and the rest swaps field equality for identity equality.

Each of these is a separate behaviour change, and the PR doesn't justify any of them. A maintainer has already pushed back on this kind of PR: cobaltt7 on #5151 and #4968 (quoted in the AI policy sweep): "we do expect you to look over what the AI did … and that submitted PRs are up to our code standards and in line with the project expectations". Black has no written AI policy, but that comment is how it works in practice.

**3. Some changes allocate more, not less, against the body's claims "Removed avoidable intermediate allocations" and "cuts allocation overhead across the hot formatting path".**
- `lines.py:484`, `Line.__str__`: `self.leaves[1:]` copies the leaf list on every `str(line)`. The old code walked `iter(self.leaves)` with no copy. `__str__` is called for every line, sometimes many times, so this is on the hot path.
- `pytree.py:429-430`, `update_sibling_maps`: the new code builds a full dict of `None` values, copies it with `.copy()`, and then overwrites every key in the loop. That's two extra full passes and a throwaway allocation compared with the two empty dicts the old code filled once.

Fix: keep the old `iter`/`next` form in `__str__`, and revert `update_sibling_maps` to the original.

**4. The PR template is ticked for work that isn't in the diff.**
- `pr-body.md:35-36` ticks "Add / update tests" and "Add new / update outdated documentation". The diff touches no test file and no doc.
- The behaviour changes in finding 2 and the removed constructor parameters (`Node(context=, fixers_applied=)`, `Leaf(fixers_applied=)`) get no tests.
- The body's opening sentence reads as machine-written: "the two most frequently instantiated objects; every token and AST node in a formatted file is one of these".

## Nit

- **`used_names` is only half removed.** The body says "`used_names` … never read anywhere". The diff deletes the hand-off at `parse.py:406`, but `Parser` still creates the set (`parse.py:233`), fills it for every NAME token (`parse.py:338`), and the PR adds it to the new `__slots__` (`parse.py:168`). The parser now builds a set that nothing reads. Delete all three.
- **Some new `__slots__` save nothing.**
  - `PgenGrammar.__slots__ = ()` (`pgen.py:15`): `grammar.Grammar` has no slots, so instances still get a `__dict__`.
  - `StringMerger.__slots__ = ()` (`trans.py:425`): its bases don't define slots either.
  - `TokenProxy.__slots__` (`driver.py:51`): there's one instance per parse, so the saving is negligible.

  Drop all three.
- **The empty-children guard in `update_sibling_maps` (`pytree.py:490`) can't fire.** The function is only called from `next_sibling`/`prev_sibling` on a child, so the parent always has at least one child. The comment `# if self.children is empty!` also reads oddly.

Lean: -15 lines possible. Most of that comes from reverting the unrelated rewrites in finding 2, the `update_sibling_maps` rewrite, the three no-op `__slots__`, and `used_names` in `Parser`.
