Important: 2, Nit: 2, Pre-existing: 0

### Important

**1. The vendored syntax skips the process in `doc/assets.md`**

- `assets/syntaxes/02_Extra/RPMSpec.sublime-syntax` (new file, whole thing). The body says it comes from `https://github.com/dreadatour/RPMSpec`, which is its own Git repo. Step 1 of `doc/assets.md` says to add a syntax "preferably in a separate Git repository which can be included as a submodule … using `git submodule add <https github link> ./assets/syntaxes/02_Extra/<repo name>`".
- The PR copies one file in instead of adding a submodule, and says nothing about why.
- `doc/assets.md` keeps a "Non-submodule additions" list so each hand-copied syntax has its source and reason on record (Nim, Rego, SML, Cabal, Lean, x86 assembly). This PR doesn't add RPMSpec to that list.
- If the file was converted from the upstream `.tmLanguage` or edited after that (the header points to the generic sublime-syntax docs, and the body only calls upstream a "ref"), it also belongs under "Manual modifications".
- Vendoring also drops the upstream license. `src/assets/build_assets/acknowledgements.rs:15` collects LICENSE and NOTICE files from the syntax source directories, so a submodule would get its license into `acknowledgements.bin` and a copied file won't.
- The same doc says "Before proceeding, verify that the syntax you wish to add meets the criteria for inclusion", and the criterion is ">10,000 downloads at Package Control". The body doesn't say whether RPMSpec meets it.
- Holds if: dreadatour/RPMSpec can be added as a submodule (it has a usable `.sublime-syntax` or `.tmLanguage` at its root), or has a LICENSE that needs attribution, or has fewer than 10,000 Package Control downloads.

**2. Valid architecture values and macros are marked `invalid.spec`**

- In `assets/syntaxes/02_Extra/RPMSpec.sublime-syntax`, the contexts pushed after `BuildArch/ExclusiveArch/ExcludeArch:` (lines 12–20) and `%ifarch/%ifnarch` (lines 38–46) give anything not in `archs` (line 65) the scope `invalid.spec` via `[^\s,]+`.
- `archs` leaves out the architectures most spec files use today: `x86_64`, `aarch64`, `armv7hl`, `ppc64le`, `riscv64`, `loongarch64`. So `ExclusiveArch: x86_64 aarch64` or `%ifarch x86_64` shows every value as an error.
- Neither pushed context includes the `%{…}` rule, so macros are flagged too. The PR's own fixture shows this: `tests/syntax-tests/highlighted/RPMSpec/bat.spec:32` renders `%{rust_arches}` in the invalid colour (`248;248;240`), not the `255;255;255` used for every other `%{…}` in the file. That line is the standard openSUSE and Fedora Rust idiom.
- The list on line 65 also has typos that break real entries:
  - `sparc64armv3l` is two arches with the `|` missing, so neither `sparc64` nor `armv3l` matches.
  - `ips` should be `mips`.
  - `ppcpseries` should be `ppc|pseries`.
  - `armv4lm` and `Sgi` aren't arch names.
  - `ppc` is listed twice.
- So the new syntax marks correct `.spec` files as wrong, and the committed fixture records that as the expected output.

### Nits

- **Dead alternatives in the conditional keyword rule.** At line 51, `%(if|else|endif|define|global|undefine|ifos|ifnos)` has no word boundary, and the `if` alternative is tried first. So `%ifos` and `%ifnos` are scoped as `%if` followed by plain `os`, and those two alternatives can never match. `%elif` and `%elifarch` (RPM ≥ 4.15) aren't covered. Fix: `%(ifos|ifnos|if|elif|else|endif|…)\b`.
- **Tag rules match anywhere in a line.** The tag rules (lines 10–29) aren't anchored with `^`. Prose inside `%description` such as `Name: foo` or `see URL: …` gets the `keyword.spec` scope.

### Lean

- Lines 31–35 (`^(Source|Patch)` with a push to `:`) never run. Line 27's `Source\d*` and `Patch\d*` already match at the same position, and line 27 comes first in the list. That's 5 lines.
- The duplicate `ppc` in line 65 can go.

Lean: -5 lines possible

I wouldn't merge this yet. It needs the `doc/assets.md` steps for a vendored syntax done (or a submodule instead), and the arch list fixed so that `x86_64`, `aarch64` and macros like `%{rust_arches}` aren't shown as errors.
