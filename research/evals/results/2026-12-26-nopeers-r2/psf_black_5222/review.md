**Important: 3, Nit: 4, Pre-existing: 0**

I couldn't run anything: Bash was denied, so every finding comes from reading the code. The body gives no way to rerun its benchmark.

---

### Important

**1. Several hunks have nothing to do with memory, and some allocate more than the code they replace.**

The title, body and CHANGES entry say "reduce memory for Node and Leaf". The diff also rewrites code that isn't about memory at all:
- `src/black/linegen.py:1058` (`should_hug` if/else turned into one assignment)
- `src/black/lines.py:197` (`_is_triple_quoted_string`)
- `src/blib2to3/pgen2/pgen.py:40,125` (`sorted()`)
- `src/black/trans.py:2264` (`ends_with_comma`)
- `src/blib2to3/pytree.py:43` (`type(val) is int`)
- making `Base` and `BasePattern` inherit from `ABC`

Body claims 3 and 4 say these changes cut allocations. Some do the reverse:
- `src/black/output.py:92`: `diff_lines.extend((line + "\n", "\\ No newline at end of file\n"))` builds a 2-tuple that the two `append` calls didn't. `src/black/trans.py:1405` does the same.
- `src/black/lines.py:484`: `"".join(map(str, self.leaves[1:]))` copies the leaves list. The old `iter(self.leaves)` + `next()` didn't.
- `src/blib2to3/pytree.py:429-430`: `update_sibling_maps` now builds `{id(x): None for x in self.children}` and then `.copy()`s it. The loop right after overwrites every one of those values, so this runs on every sibling-map rebuild for no effect. The `if previous is not None` guard covers empty `children`, but the old code never hit that case.
- `pytree.py:939,970,1034`: `r = r0 | r1` allocates exactly one dict, the same as `r = {}; r.update(...)` did.

`policy.md` shows black maintainers closing PRs like this: "This contribution is frivolous. Please do not file slop PRs using automated tooling" (#5088, #5089). In #5151/#4968 they asked that "submitted PRs are up to our code standards". The other perf entries in this CHANGES section (#5177–#5232) each name one hot path and how it got cheaper. This one bundles unrelated rewrites behind a benchmark nobody can rerun. A maintainer would ask for the `__slots__` change on its own, measured.

Basis: read

**2. The 75 MB → 20 MB number probably doesn't apply to the build most users install, and the new constructs haven't been shown to compile under mypyc.**

`pyproject.toml:144-162` compiles `src/blib2to3/pytree.py`, `lines.py`, `brackets.py`, `comments.py`, `ranges.py` and `trans.py` with mypyc for the PyPI wheels. Only `output.py` and a few other files are excluded. `src/blib2to3/pgen2/grammar.py:103` says it plainly: "mypyc generates objects that don't have a `__dict__`". So `Node` and `Leaf` in the shipped wheels already store attributes without a per-instance dict, which is the overhead `__slots__` removes. The "synthetic benchmark" must have measured an uncompiled install, and the body doesn't say so.

The PR also adds `@dataclass(slots=True)` to six classes, hand-written `__slots__` to native classes, and `ABC` bases. `.github/workflows/diff_shades.yml:26` builds with `HATCH_BUILD_HOOKS_ENABLE: "1"`, so mypyc compiles this code in CI. The body shows no compiled build or compiled measurement.

Holds if: mypyc compiles `Node`/`Leaf` as native classes without `__dict__` (I took this from the repo's comment and didn't build it), and either the benchmark was run uncompiled or mypyc rejects or mishandles `dataclass(slots=True)`/`__slots__`.

Basis: argued (the mypyc behaviour is inferred, not built)

**3. Making `Base` an `ABC` gives `Leaf` and `Node` the `ABCMeta` metaclass, which slows down `isinstance` checks the code makes constantly.**

`src/blib2to3/pytree.py:55`: `class Base(ABC)`. With a plain `type` class, `isinstance(x, Leaf)` skips the `__instancecheck__` call. With `ABCMeta`, every check where `type(x) is not Leaf` goes through `ABCMeta.__instancecheck__`. There are 75 `isinstance(…, Leaf|Node)` calls in `src/`: 22 in `linegen.py`, 14 in `lines.py`, 13 in `nodes.py`, 12 in `comments.py`. A Node passed to `isinstance(node, Leaf)` is exactly the miss case, and it's common.

The `ABC` change saves no memory. It replaces the `__new__` asserts and `raise NotImplementedError` bodies, so a memory PR ships a CPU cost it never measured. It also adds a new metaclass to mypyc-compiled classes (see #2).

Basis: argued (CPython's isinstance dispatch is from memory; I didn't time it)

---

### Nits

- **Prefix handling changed.** `src/blib2to3/pytree.py:487`: `self._prefix = prefix or self._prefix` changes the old `if prefix is not None`. `Leaf(t, v, context=("  ", (1, 0)), prefix="")` now keeps `"  "`, where it used to keep `""`. No caller in `src/` passes both, but this is a silent change to a public argument. Basis: read
- **`Node` no longer copies its children list.** `pytree.py:69`: `self.children = children or []` drops `Node`'s old `list(children)` copy. A non-empty list is now shared with the caller, but an empty one is swapped for a fresh list. The in-repo callers (`linegen.py:1819`, `nodes.py:1025`, `pytree.convert`) don't reuse their list afterwards. Basis: read
- **`used_names` is only half removed.** The body says it was removed as dead, but `Parser` still fills it (`src/blib2to3/pgen2/parse.py:233`, `:338`) and the PR gives it a new slot (`parse.py:168`). Either remove all three or drop the claim. Separately, `TokenProxy.__slots__` lists `"logger"` (`driver.py:51`), which nothing ever sets. Basis: read
- **`BasePattern` lost its guard.** `pytree.py:567`: `BasePattern(ABC)` has no abstract methods, so removing the `assert cls is not BasePattern` in `__new__` means `BasePattern()` now constructs where it used to fail. Basis: read

---

Lean: about 35 lines could go by reverting the non-memory hunks in #1 (linegen, lines `__str__` and `_is_triple_quoted_string`, output, both trans hunks, pgen, `update_sibling_maps`, the `r0 | r1` rewrites).

I wouldn't merge this as it stands. I'd ask for just the `__slots__` change for `Node`/`Leaf`, without `ABC`, with before/after numbers on both the compiled and the pure-Python build.
