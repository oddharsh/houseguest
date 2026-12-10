Checking the syntax file against bat's asset rules in `doc/assets.md`; writing up now.

**Important: 3, Nit: 3, Pre-existing: 0**

## Important

**1. The syntax file is copied into the repo, not added as a submodule, and the required doc note is missing** (`assets/syntaxes/02_Extra/RPMSpec.sublime-syntax`)
- The rule, from `doc/assets.md` step 1: *"Find a Sublime Text syntax for the given language, preferably in a separate Git repository which can be included as a submodule (under `assets/syntaxes`) using `git submodule add …`"*.
- The body names a separate upstream repo for this syntax ("ref: https://github.com/dreadatour/RPMSpec"). That is the case the submodule step is for. The PR doesn't change `.gitmodules`.
- When maintainers do accept a hand-copied file, they record it under `doc/assets.md` → "### Non-submodule additions", with the source and the reason (see the Nim, Rego, SML, Cabal and Lean entries). This PR adds no such entry and gives no reason for skipping the submodule.
- The body also doesn't say whether the file was converted from a `.tmLanguage` or edited by hand. Edits like that go under "### Manual modifications" in the same doc.
- Also missing: `doc/assets.md` says "**Important:** Before proceeding, verify that the syntax … meets the criteria for inclusion". The criterion is "More than 10,000 downloads at Package Control". The body gives no download count.
- Fix: add the upstream repo with `git submodule add`. Or, if there's a real reason not to, add a "Non-submodule additions" entry that gives it, and state the Package Control count in the body.

**2. The `archs` list flags common, valid architectures and macros as `invalid`** (`RPMSpec.sublime-syntax:65`, used by the rules at `:12` and `:38`)
- After a `BuildArch:` / `ExclusiveArch:` / `ExcludeArch:` / `%ifarch` / `%ifnarch` keyword, any token not in `archs` gets `invalid.spec` (`:19`, `:45`). The list is old and has typos:
  - `x86_64`, `aarch64`, `armv7hl`, `ppc64le`, `riscv64` and `%ix86` are all missing. So `ExclusiveArch: x86_64 aarch64` or `%ifarch x86_64` paints both arches as errors.
  - `sparc64armv3l` is missing a `|`, so neither `sparc64` nor `armv3l` matches.
  - `ips` should be `mips`.
  - `ppcpseries` should probably be `ppc|pseries`.
- Any macro after these keywords is flagged too. The PR's own fixture shows it: `tests/syntax-tests/highlighted/RPMSpec/bat.spec:32` renders `ExclusiveArch:  %{rust_arches}` in `38;2;248;248;240`, which is Monokai's `invalid` foreground. Normal text is `…242`. A valid line from openSUSE's real `bat.spec` shows up as an error, and the snapshot locks that in.
- Fix: either drop the `invalid.spec` fallback and let unknown tokens fall through, or `include: main` (so `%{…}` gets highlighted) and bring the arch list up to date.

**3. Keyword rules match anywhere on a line, and the `^(Source|Patch)` rule can run past the end of the line**
- `:31-35`: `^(Source|Patch)` pushes a context with `meta_scope: keyword.spec` whose only exit is `':'`. It has no `$` exit.
  - For `Source:` or `Patch1:`, the earlier rule at `:27` already matches, so this rule only fires on lines that start with `Source`/`Patch` without a colon right after.
  - Example: in a `%description` or `%changelog`, a line such as `Patches from upstream were applied` turns the rest of that line, and every following line, into `keyword.spec` until the next `:` anywhere in the file.
  - Fix: delete the rule. `Source\d*:`/`Patch\d*:` at `:27` already cover the real tags. Failing that, add `- match: $\n pop: true`.
- `:10, :21, :23, :25, :27, :29`: the tag patterns (`Name:`, `Group:`, `License:`, `Summary:`, `Requires:`, …) have no `^` anchor. Prose in `%description` or `%changelog`, e.g. `Upstream License: see COPYING`, or `URL:` inside a sentence, gets highlighted as a preamble tag. Fix: anchor them with `^\s*`. RPM tags only appear at the start of a line.

## Nit

- `:65`: `ppc|ppc` is listed twice. `:29` can be `(Name|Version|Release|U[Rr][Ll]):`. RPM tags are actually case-insensitive, so `(?i)` on the tag rules would be cleaner than listing case variants one by one.
- `:53-57`: `%\{` pushes a context whose only exit is the first `}`. In nested macros like `%{?with_foo:%{bar}}`, the inner `}` closes it early and leaves a stray `}` outside. An unclosed `%{` paints the rest of the file. Adding `include: main` or a `$` pop would fix both.
- `:65`: the `archs` scope is `constant.other`, while every other scope in the file ends in `.spec`. Use `constant.other.spec` for consistency.

The test fixture is SUSE's spec file. Its header puts it under the package's own license (Apache-2.0 OR MIT), which `doc/assets.md` step 4 allows, so I'm not raising that.

Lean: -5 lines possible (the redundant `^(Source|Patch)` push rule at `:31-35`, and the duplicate `ppc`).

I wouldn't merge this as is. The submodule/documentation issue alone means sending it back, and the `invalid` highlighting is visible in the PR's own snapshot.
