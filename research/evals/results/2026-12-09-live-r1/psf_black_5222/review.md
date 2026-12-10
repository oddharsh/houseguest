Important: 4, Nit: 3, Pre-existing: 0

I'd close this. The PR is titled "Memory Optimizations", but about half the diff is unrelated cleanup. The headline number has no reproduction behind it, and one of the body's claims is false in the diff itself.

### Important

**1. The memory and speed claims have no proof, and the build users actually install probably doesn't see them.**
- **Memory:** the body says "peak memory 75.325 MB → 20.107 MB" from "a synthetic benchmark". It gives no script, no input, no interpreter and no build type.
- **The shipped build:** `pytree.py`, `lines.py`, `brackets.py`, `comments.py`, `linegen.py`, `trans.py` and `blib2to3/pgen2/*` are all compiled with mypyc in the released wheels. None of them is in the exclude list at `pyproject.toml:148-162`. Compiled classes already have fixed attribute layouts with no per-instance `__dict__`. So adding `__slots__` and `@dataclass(slots=True)` mainly helps the pure-Python install. The body doesn't say which build it measured.
- **Speed:** "cuts allocation overhead across the hot formatting path" is a speed claim with no before/after timing.
- **Possible slowdown:** `class Base(ABC)` (`pytree.py:55`) gives `Node` and `Leaf` the `ABCMeta` metaclass. In pure Python, every `isinstance(x, Leaf)` that fails then goes through `ABCMeta.__instancecheck__`. That pattern appears 43 times under `src/` (`linegen.py` and `nodes.py` have 10 each). That cost could cancel some of the gain, and nobody measured it.
- **Fix:** attach the benchmark script plus base and head numbers for both the compiled and pure-Python builds, or drop the numbers.

**2. The body says `used_names` was removed as a dead field, but the parser still builds it on every token.**
- The diff only deletes the line that copied it onto the root node (`parse.py:403`).
- `Parser.__init__` still creates it (`parse.py:233`).
- `Parser.shift` still calls `self.used_names.add(value)` for every NAME token (`parse.py:338`).
- The PR even adds `"used_names"` to the new `Parser.__slots__` (`parse.py:168`).
- So a set that nothing reads is still filled with every identifier in the file. That is the kind of allocation the PR says it removes. Either remove all three, or stop calling it removed.

**3. Unrelated refactors are bundled into a memory PR (a second concern).** None of these affect memory, and each one needs a reviewer to check it for behavior changes:
- `linegen.py:1057-1062`: the `should_hug` if/else becomes a single assignment.
- `lines.py:197-200`: `_is_triple_quoted_string` is collapsed into one expression.
- `lines.py:479-490`: `Line.__str__` is rewritten. `self.leaves[1:]` now copies the list where the old iterator didn't, so this is not obviously a memory win.
- `output.py:92`: two `append` calls become one `extend`. `output.py` isn't even compiled and is listed as "Not performance sensitive" in `pyproject.toml:151-154`.
- `trans.py:1402-1408`: the same append-to-extend change in `_toggle_fexpr_quotes`.
- `trans.py:2264`: the `ends_with_comma` assignment.
- `pgen.py:40,125`: two `sorted()` swaps. `pgen.py:51-54`: a list comprehension, plus renaming `next` to `next_`.
- `pytree.py:43`: `type(val) == int` becomes `type(val) is int`.
- `pytree.py:622`: a ternary.
- `pytree.py:815`: the lambda is removed.
- `driver.py:19`: the `import io` is removed.
- `pytree.py:93-123`: `Base`/`BasePattern` are converted to `ABC` with `@abstractmethod`, which changes the error you get when instantiating them (`TypeError` instead of `AssertionError`).
- `eq=False` / `repr=False` added to `BracketTracker`, `Line`, `ProtoComment`, `RHSResult`, `LinesBlock`, `EmptyLineTracker`, `_LinesMapping` and `ReleaseRange`. Neither option saves memory. `eq=False` also changes behavior: `Line` and `BracketTracker` switch from field-by-field `==` to identity comparison, and become hashable. `repr=False` turns a debug `print(rhs)` into `<RHSResult object at 0x…>`.

Maintainers have already pushed back on this shape. From #5151 / #4968 (`policy.md`): "we do expect you to look over what the AI did … and that submitted PRs are up to our code standards". From #5089: "Please do not file slop PRs using automated tooling." Fix: cut this PR down to the `__slots__` change on `Node`/`Leaf`, the `fixers_applied` removal and the `used_names` removal, and send everything else separately or drop it.

**4. The checklist claims work that isn't in the diff.**
- The body ticks "Add / update tests if necessary" and "Add new / update outdated documentation", but the diff touches no test and no doc.
- It ticks "Implement any code style changes under the `--preview` style", which doesn't apply here and is ticked anyway.
- The `PULL_REQUEST_TEMPLATE.md` comment does say to tick items that don't apply. But a fully ticked list next to a diff with no tests is the pattern maintainers flag as unreviewed AI output (#5151).
- Untick the items, or add a test that would catch a regression. For example, construct a `Leaf` and a `Node` and assert they have no `__dict__` attribute (true only for the pure-Python build).

### Nit

1. **`__slots__ = ()` does nothing in two places.**
   - `trans.py:425` (`StringMerger`): its bases `StringTransformer` (`trans.py:209`) and `CustomSplitMapMixin` (`trans.py:345`) don't define `__slots__`, so instances still get a `__dict__`.
   - `pgen.py:15` (`PgenGrammar`): `grammar.Grammar` has no slots either.
   - Delete both.

2. **`update_sibling_maps` (`pytree.py:478-479`) fills both dicts with `None` for every child and then overwrites every one of those keys in the loop.** That's an extra pass and extra allocation in a PR about allocation. The only real fix in there is the empty-children guard.
   - Keep the original `_prev`/`_next` body.
   - Add just `if previous is not None:` before the last assignment.

3. **The comment at `pytree.py:490` says the opposite of the code.** `if previous is not None:  # if self.children is empty!` is the branch where children are *not* empty. Reword it or drop it.

Lean: -5 lines possible (the two no-op `__slots__` blocks and the dict pre-fill in `update_sibling_maps`), plus most of the diff if the refactors in Important 3 are split out.
