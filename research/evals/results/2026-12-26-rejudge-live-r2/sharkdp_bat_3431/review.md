Important: 3, Nit: 3, Pre-existing: 0

The grammar paints valid arch lines as errors, and its own test fixture shows it doing so. I'd request changes.

### Important

**1. The arch list marks common, valid architectures as `invalid.spec`, and the committed fixture records one such case as correct**

`BuildArch`/`ExclusiveArch`/`ExcludeArch` (`RPMSpec.sublime-syntax:30-38`) and `%ifarch`/`%ifnarch` (`:56-64`) push a context. Inside it, anything not in `archs` falls through to `'[^\s,]+'` and gets scope `invalid.spec`. The `archs` regex at `:83` is wrong in several places:
- `x86_64`, `aarch64`, `ppc64le`, `riscv64`, `armv7hl` and `i386`'s siblings like `x86_64_v2` are missing. So `BuildArch: x86_64` and `%ifarch aarch64` are painted invalid, and those are the most common arch lines in real spec files.
- `sparc64armv3l` is two alternatives with the `|` missing between them. Neither `sparc64` nor `armv3l` matches.
- `ips` should be `mips`.
- `ppc` is listed twice.
- `iseries|ppcpseries` should be `ppciseries|ppcpseries`.
- Macros aren't allowed in the arch context either. The fixture shows the result: `tests/syntax-tests/highlighted/RPMSpec/bat.spec:32` renders `ExclusiveArch:  %{rust_arches}` in `248;248;240`, Monokai's `invalid` foreground. So the regression test pins this bug as the expected output.

Fix: add `- include: main`-style macro matching (or a `%\{…\}` match) to both arch contexts, and fix the list.

**2. `^(Source|Patch)` pushes a keyword scope that only pops on `:`, so it runs across lines**

`RPMSpec.sublime-syntax:49-53`: in a `%description` or `%changelog` body, a line starting "Patches from upstream…" or "Source tarball now…" matches `^(Source|Patch)`. Everything after it is then scoped `keyword.spec` until the next `:` anywhere in the file, which can be many lines later. The rule is also redundant: `:45` already scopes `Source\d*:` and `Patch\d*:`. Delete `:49-53`.

**3. The syntax was hand-copied from a standalone Git repo, which skips the asset process in `doc/assets.md`**

`doc/assets.md` step 1 says: "Find a Sublime Text syntax for the given language, preferably in a separate Git repository which can be included as a submodule … using `git submodule add`." The body cites https://github.com/dreadatour/RPMSpec as the source, which is a separate Git repository. Yet the file was added by hand instead of as a submodule. The same author's previous syntax PR (#3424) did use a submodule (`.gitmodules:282`, `assets/syntaxes/02_Extra/Gomod`).

Hand-added files are listed with their reasons under "### Non-submodule additions" in `doc/assets.md` (Nim, Rego, SML, Cabal, Lean). This PR adds no such entry, doesn't say whether the file was converted from `.tmLanguage`, and doesn't state the upstream license.

`doc/assets.md` also says: "Before proceeding, verify that the syntax you wish to add meets the criteria for inclusion", and the criterion is "More than 10,000 downloads at Package Control". The body doesn't claim that.

Fix: use a submodule, or add a Non-submodule entry explaining why, plus the license, plus the download count.

Holds if: dreadatour/RPMSpec is under a license that allows redistribution and has a Package Control listing; neither can be checked offline.

### Nit

- **Unanchored patterns match inside prose.** The header-tag patterns at `:28-48` (`'(Name|Version|Release|Url|URL):'` etc.) aren't anchored to `^`, so "Version:" or "Summary:" in the middle of a `%description` sentence is highlighted as a keyword. `%(if|else|endif|define|global|…)` at `:69` has no `\b`, so `%ifos` matches as `%if` followed by plain `os`, and a user macro like `%globalfoo` matches as `%global`. Also, `%elif` is missing.
- **Scope names don't follow the usual conventions.** They are `keyword.spec` and a bare `constant.other` (`:84`, no `.spec` suffix), instead of the standard `keyword.other.*` and `constant.other.*.spec`. Themes still colour them, so this is cosmetic.
- **The body doesn't say how the file was obtained.** "ref: https://github.com/dreadatour/RPMSpec" doesn't say whether the file is a verbatim copy, a conversion, or modified. A reviewer has to diff it against upstream to know which typos (finding 1) are inherited.

Lean: -5 lines possible (`:49-53`)
