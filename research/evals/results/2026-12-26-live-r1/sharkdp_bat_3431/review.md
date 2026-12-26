Important: 2, Nit: 3, Pre-existing: 0

### Important

**1. Wrong highlighting: the most common architectures and arch macros are scoped `invalid.spec`**

- `assets/syntaxes/02_Extra/RPMSpec.sublime-syntax:12-20` (`BuildArch`/`BuildArchitectures`/`ExclusiveArch`/`ExcludeArch`) and `:39-47` (`%ifarch`/`%ifnarch`) push a context that tries `include: archs` first. Any other token goes to `'[^\s,]+'`, which is scoped `invalid.spec`.
- The `archs` list at `:64-66` has no `x86_64`, `aarch64`, `ppc64le`, `armv7hl` or `riscv64`. It also has a typo, `sparc64armv3l` (a `|` is missing), so neither `sparc64` nor `armv3l` ever matches.
- So `ExclusiveArch: x86_64 aarch64` and `%ifarch x86_64` both get their arches flagged as invalid. So does any arch macro such as `%{ix86}` or `%{rust_arches}`. Those are the values most real spec files use.
- The PR's own fixture shows this. In `tests/syntax-tests/highlighted/RPMSpec/bat.spec`, the line `ExclusiveArch:  %{rust_arches}` renders `%{rust_arches}` as `38;2;248;248;240`. Every other `%{…}` in the file is `255;255;255` (`variable.other.spec`), and ordinary text is `248;248;242`. The macro fell through to the `invalid.spec` rule.
- Fix: add the current arches and let `%\{…\}` / `%name` match inside the arch context before the invalid catch-all. Or drop the `invalid.spec` rule entirely.
- Basis: read. The scope comes from the regexes and the fixture output. One step is inferred: in a real terminal, Monokai Extended's `invalid` rule also paints a pink background, which the fixture's foreground-only escapes don't show.

**2. Process: a vendored syntax that isn't a submodule, with no entry in `doc/assets.md` and no license or attribution**

- `doc/assets.md:11-12` asks for a submodule "preferably". Its "Non-submodule additions" section (`doc/assets.md:92-105`) records the origin of every syntax copied in by hand: Nim, Rego, SML, Cabal, Lean, x86 assembly. Its "Manual modifications" section (`:79-90`) records edits made after conversion.
- This PR copies a converted grammar from `https://github.com/dreadatour/RPMSpec` straight into `02_Extra/` and adds neither entry. The only record of where it came from is a `ref:` line in the PR body.
- `--acknowledgements` is built from `LICENSE`/`NOTICE` files found next to assets (`src/assets/build_assets/acknowledgements.rs:15-17`). A loose `.sublime-syntax` file therefore brings no license text with it. Neither the file nor the body says what license upstream uses.
- Fix: add a bullet under "Non-submodule additions" that names the upstream and says why it isn't a submodule (for example, upstream only ships `.tmLanguage`). If upstream's license needs attribution, carry it in as well.
- Holds if: dreadatour/RPMSpec is under a license that requires attribution, or has no license. The doc-entry half holds either way.
- Basis: argued. The missing doc entry is read; upstream's license can't be checked offline.

### Nits

- **Inclusion criterion not addressed.** `doc/assets.md:77` sets the bar for new syntaxes at "More than 10,000 downloads at Package Control". The body doesn't say whether RPMSpec meets it, or why issue #2605 should be an exception. A maintainer will ask. Basis: read (the download count itself can't be checked offline).
- **A line starting with `Source` or `Patch` turns following lines into keywords.** `RPMSpec.sublime-syntax:31-35`: `^(Source|Patch)` pushes `meta_scope: keyword.spec` and pops only at `':'`. Take a `%description` line like `Patches from upstream are applied below`: it is scoped keyword until the next colon, which can be many lines later. Every real `SourceN:`/`PatchN:` header is already matched by the rule at `:27`, so this rule only fires on the false positives. Delete it. Basis: read.
- **Header keywords match mid-line.** The header rules at `:9`, `:21-30` aren't anchored with `^`. Text such as `Requires:` or `URL:` inside a `%description` paragraph or a `%changelog` entry is highlighted as a header keyword. The fix is to anchor them with `^` (the section rules at `:48`/`:50` already are). Basis: read.

Lean: -5 lines possible (the dead `^(Source|Patch)` rule at `:31-35`; the two identical arch-list push blocks could also share one named context).

I'd request changes: the arch highlighting is broken in the PR's own fixture, and the provenance entry is missing.
