Writing up the review now. I read the diff, the body, CONTRIBUTING.md, `doc/assets.md` and `.gitmodules`. Bash was blocked, so I couldn't run `git blame` or the syntax tests. The analysis below comes from reading the files.

Important: 3, Nit: 3, Pre-existing: 0

## Important

**1. The syntax is copied in as a loose file, but the repo's documented process asks for a submodule, or for a listed exception.**
- `doc/assets.md` step 1 says: "Find a Sublime Text syntax for the given language, preferably in a separate Git repository which can be included as a submodule (under `assets/syntaxes`) using `git submodule add <https github link> ./assets/syntaxes/02_Extra/<repo name>`".
- The body links a standalone upstream repo (`https://github.com/dreadatour/RPMSpec`). Yet the diff doesn't touch `.gitmodules`; it adds a hand-written file at `assets/syntaxes/02_Extra/RPMSpec.sublime-syntax`.
- Every loose syntax in the repo is listed with its reason under "Non-submodule additions" in `doc/assets.md:92-105` (Nim, Rego, SML, Cabal, Lean, x86_64 asm). This PR adds no such entry.
- If the file was converted from a `.tmLanguage` file or edited by hand, the "Manual modifications" list (`doc/assets.md:79-90`) needs an entry too. The body doesn't say which of these it is.
- The body also doesn't address the inclusion rule in `doc/assets.md:77`: "More than 10,000 downloads at [Package Control]". The doc asks you to check that first: "**Important:** Before proceeding, verify that the syntax you wish to add meets the criteria for inclusion."
- Fix: add it as a submodule. If you can't, add an entry under "Non-submodule additions" saying where the file came from and what you changed, and state the Package Control download count in the body.
- Holds if: the upstream RPMSpec package is a usable Sublime syntax repo (or `.tmLanguage` file) that a submodule could point at.

**2. Common and current architectures, plus any macro, get scoped `invalid.spec`, and the committed test output already shows it.**
- In the `BuildArch|…|ExclusiveArch|ExcludeArch:` push (`RPMSpec.sublime-syntax:12-19`) and the `%ifarch|%ifnarch` push (`:36-44`), any token that isn't in `archs` matches `[^\s,]+` and gets `invalid.spec`.
- The `archs` list at `:83` is broken:
  - `x86_64`, `aarch64`, `ppc64le`, `armv7hl` and `riscv64` are missing.
  - `sparc64armv3l` is missing a `|`, so neither `sparc64` nor `armv3l` matches.
  - `ips` should be `mips`.
  - `ppc|ppc` is listed twice.
  - `ppc|iseries` should be `ppciseries`.
- The pushes also don't include the `%{…}` macro rule, so `%ifarch %{ix86}` and `ExclusiveArch: %{rust_arches}` come out as invalid.
- You can see this in the committed snapshot. At `tests/syntax-tests/highlighted/RPMSpec/bat.spec:32`, `%{rust_arches}` renders as `248;248;240`, Monokai's invalid style. Every other `%{name}` in the file renders as `255;255;255`.
- Concrete cases: `ExclusiveArch: x86_64 aarch64` and `%ifarch x86_64` both highlight the arch as an error. These are among the most common lines in real spec files.
- Fix:
  - Add `- include: main`, or at least the `%\{` rule, to both pushes.
  - Fix the arch list, or drop the `invalid.spec` fallback entirely. Dropping it deletes 4 lines and removes the false errors.
- The test file only uses `noarch` and one macro, so it wouldn't catch any of this. Add an `ExclusiveArch: x86_64 aarch64` line and an `%ifarch %{ix86}` line.

**3. The test file is copied from openSUSE (Copyright (c) 2025 SUSE LLC) without the attribution step the docs ask for.**
- `doc/assets.md:55-62`: "If you have copied the file from somewhere else, please make sure that the file *may* be copied under the respective license … If it requires attribution, please add a `LICENSE.md` in the same folder".
- `tests/syntax-tests/source/RPMSpec/bat.spec:4-13` says its license is the package's own (Apache-2.0 OR MIT). MIT requires keeping the notice, so attribution applies.
- No `tests/syntax-tests/source/RPMSpec/LICENSE.md` was added, and the body doesn't mention where the file came from.
- Fix: add the `LICENSE.md`, or write a small spec file yourself. A hand-written one could also cover the cases in finding 2.

## Nit

1. **Header-tag rules aren't anchored, so body text gets keyword colours.**
   - Every tag rule at `RPMSpec.sublime-syntax:28-48` (e.g. `'(Name|Version|Release|Url|URL):'`) has no `^`.
   - Example: a `%description` line like `Set the URL: field…` colours `URL:` as a keyword.
   - `Requires\(.*\):` and `Summary\(.*\):` are greedy, so they can run to the last `):` on the line.
   - Anchoring with `^` costs nothing.

2. **Some rules can never take effect.**
   - The `^(Source|Patch)` push (`:49-53`) never fires for `Source0:` or `Patch1:`, because `Source\d*:` / `Patch\d*:` on `:45` match first at the same position.
   - In `%(if|else|endif|define|global|undefine|ifos|ifnos)` (`:69`), `if` comes first in the alternation. So `%ifos` matches as `%if` followed by plain `os`, and the `ifos|ifnos` alternatives are dead.
   - `%elif`, `%elifarch` and `%elifos` aren't covered at all.
   - Fix: put the longer alternatives first and add `\b`.

3. **The body is thin for a syntax addition.**
   - It doesn't say whether the file is a verbatim copy, a conversion or an edit of dreadatour/RPMSpec.
   - It doesn't say whether `bat --list-languages` and `tests/syntax-tests/update.sh` were run locally (steps 5–6 of `doc/assets.md`).

## Lean
- `:28-48`: six separate tag rules all set `scope: keyword.spec`. They can be one rule, or two if you split out the `\(.*\)` forms.
- `:49-53`: the dead `^(Source|Patch)` push can go.
- `:17-19` / `:41-44`: if you drop the `invalid.spec` fallback (finding 2), both pushes lose that rule.

Lean: -18 lines possible

I wouldn't merge this as is. I'd request changes on findings 1 and 2: the syntax needs to come in the documented way (submodule, or a listed exception with its source), and real spec files shouldn't have their arch lines marked as errors.
