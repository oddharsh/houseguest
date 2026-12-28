Important: 3, Nit: 2, Pre-existing: 0

### Important

**Repo process: the syntax is copied in by hand when a standalone repo exists**

1. `assets/syntaxes/02_Extra/RPMSpec.sublime-syntax` (new file). `doc/assets.md:11-13` says: "Find a Sublime Text syntax for the given language, preferably in a separate Git repository which can be included as a submodule … using `git submodule add <https github link> ./assets/syntaxes/02_Extra/<repo name>`". The PR body names that repo (`ref: https://github.com/dreadatour/RPMSpec`). Even so, the PR copies a single `.sublime-syntax` file into `02_Extra` and adds no `.gitmodules` entry.
   - The closest peer, Gomod, was added the expected way: `.gitmodules:281-282` has `[submodule "assets/syntaxes/02_Extra/Gomod"]`. Its CHANGELOG entry sits right above this one and is by the same author.
   - When a syntax can't be a submodule, the repo asks for a note under `doc/assets.md:92` "### Non-submodule additions" explaining why, as Nim, Rego, SML, Cabal and Lean have. This PR adds no such note.
   - Because there's no submodule, the upstream license never reaches the `assets/syntaxes/02_Extra/<repo>` directory, which is where bat collects license files from. So the copied grammar ships with no attribution.
   - Holds if: dreadatour/RPMSpec holds a usable `.tmLanguage` or `.sublime-syntax` that can be added as a submodule. I couldn't check that offline.

   Basis: read

**Syntax correctness: valid spec content gets scoped `invalid.spec` or `keyword.spec`**

2. `assets/syntaxes/02_Extra/RPMSpec.sublime-syntax:12-20` and `:38-46`, together with the `archs` list at `:63-65`. After `BuildArch:`, `BuildArchitectures:`, `ExclusiveArch:`, `ExcludeArch:`, `%ifarch` or `%ifnarch`, any token outside `archs` is matched by `[^\s,]+` and scoped `invalid.spec`. The `archs` list is missing the arches most real specs use: `x86_64`, `aarch64`, `ppc64le`, `riscv64`, `armv7hl`, `i386`-family macros. It also has typos:
   - `sparc64armv3l` is missing a `|` between `sparc64` and `armv3l`.
   - `ips` should be `mips`.
   - `armv4lm` looks like a typo for `armv4l`.
   - `ppcpseries` should probably be `ppc|pseries`.
   - `ppc|ppc` is a duplicate.

   Concrete cases:
   - `BuildArch: x86_64` and `%ifarch x86_64 aarch64` are both marked invalid.
   - Macros are marked invalid too. The PR's own fixture shows this at `tests/syntax-tests/highlighted/RPMSpec/bat.spec:33`: `ExclusiveArch:  %{rust_arches}` renders `%{rust_arches}` as `38;2;248;248;240` (Monokai's invalid foreground). Every other `%{…}` macro in the file renders as `255;255;255`. The PR's CHANGELOG entry and test commit present this output as correct.

   Basis: read

3. `assets/syntaxes/02_Extra/RPMSpec.sublime-syntax:31-35`. `match: ^(Source|Patch)` pushes a context with `meta_scope: keyword.spec` that only pops on `':'`. Syntect keeps pushed contexts across lines. Real `SourceN:` and `PatchN:` tags are already handled at `:27-28`, so this rule only fires on lines that start with "Source" or "Patch" but are not tags. Example:

   ```
   %description
   Source code highlighter for the terminal
   with git integration.

   %prep
   ```

   Every line after "Source" stays `keyword.spec` until the next `:` anywhere in the file. That could be the next `Summary:` tag, many lines later, and it swallows `%prep` and everything between.

   Basis: read (I couldn't run bat with the new syntax compiled in, so how far the scope runs is reasoned from the rule, not observed)

### Nits

- `RPMSpec.sublime-syntax:50`: `'%(if|else|endif|define|global|undefine|ifos|ifnos)'` has no trailing word boundary. Because `if` comes before `ifos` in the alternation, `%ifos linux` scopes only `%if` as the keyword, and `%elif`/`%elifarch` are not recognized. Basis: read
- `RPMSpec.sublime-syntax:21-30`: the tag rules aren't anchored with `^`. Prose inside `%description` such as `This package Requires: nothing` highlights `Requires:` as a keyword, unlike `^(Source|Patch)` and the section headers, which are anchored. Basis: read

I wouldn't merge this as it stands. It should be a submodule, or carry a documented non-submodule note with the upstream license. The arch list needs fixing so that common arches and macros aren't marked invalid, and the runaway `Source`/`Patch` context should be removed.
