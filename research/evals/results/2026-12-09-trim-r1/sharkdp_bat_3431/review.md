Important: 2, Nit: 2, Pre-existing: 0

## Important

### Class 1: Valid architecture names are highlighted as errors (`invalid.spec`)

**`assets/syntaxes/02_Extra/RPMSpec.sublime-syntax:12-20`, `:38-46`, `:65`.** After `BuildArch:`, `BuildArchitectures:`, `ExclusiveArch:`, `ExcludeArch:`, `%ifarch` and `%ifnarch`, the syntax pushes a context. In that context any token the `archs` list doesn't match falls through to `'[^\s,]+'` and gets `invalid.spec`, which Monokai draws white on red. The `archs` list at line 65 is out of date and has typos:
- It has no `x86_64`, `aarch64`, `ppc64le`, `armv7hl`, `riscv64` or `loongarch64`. Those are the arches modern spec files actually use.
- `sparc64armv3l` is two names run together with a missing `|`, so neither `sparc64` nor `armv3l` matches.
- `ips` should be `mips`.
- `ppc` appears twice.

Concrete cases:
- `ExclusiveArch:  x86_64 aarch64` and `%ifarch x86_64` both render as errors.
- Macros on those lines do too. The PR's own fixture shows this: `tests/syntax-tests/highlighted/RPMSpec/bat.spec:32` (`ExclusiveArch:  %{rust_arches}`) prints `%{rust_arches}` as `38;2;248;248;240`. That is Monokai's `invalid` foreground, not the `255;255;255` used for every other `%{...}` in the file. So the committed regression output locks in a false error on the test's own sample.

On Fedora, openSUSE and RHEL spec files, users would see bat flag correct lines as errors. A maintainer would want the arch list updated, macros allowed in that context (e.g. `include` the `%\{` rule before the `invalid` fallback), or the `invalid` fallback dropped.

### Class 2: Vendored syntax doesn't follow `doc/assets.md`

**`assets/syntaxes/02_Extra/RPMSpec.sublime-syntax` (whole file), `doc/assets.md`.** The body says the syntax comes from `https://github.com/dreadatour/RPMSpec`, which is a standalone Git repo. Step 1 of `doc/assets.md` says: "Find a Sublime Text syntax for the given language, preferably in a separate Git repository which can be included as a submodule … using `git submodule add <https github link> ./assets/syntaxes/02_Extra/<repo name>`". The previous addition by the same author (Go modules, #3424) was a submodule in `.gitmodules`.

If the file had to be converted or edited, so a submodule wasn't possible, the repo's convention is to record that:
- under `### Non-submodule additions` in `doc/assets.md` (as done for Nim, Rego, SML, Cabal and Lean);
- and, for edits, under `### Manual modifications`.

The PR does neither. The vendored file also carries no license or attribution, and neither the body nor the repo says what license dreadatour/RPMSpec uses. A maintainer would want the submodule, or the doc entry plus confirmation that the upstream license allows inclusion.

## Nits

- **`RPMSpec.sublime-syntax:23-30`.** The tag-keyword rules (`'(Name|Version|Release|Url|URL):'`, `'(Copyright|License|Summary|…):'`, etc.) aren't anchored to line start. So `Version:` or `URL:` inside `%description` prose or `%install` shell code gets highlighted as a tag. Using `^\s*(…):` would fix it.
- **`tests/syntax-tests/source/RPMSpec/bat.spec`.** It's copied from openSUSE ("Copyright (c) 2025 SUSE LLC"). Its own header licenses it under bat's license, so it's compatible. Still, step 4 of `doc/assets.md` asks for a `LICENSE.md` beside copied test files that need attribution. A one-line source note would settle it.

Wouldn't merge as is: the false error on `%{rust_arches}` in the PR's own fixture shows the arch handling is broken for common real spec files.
