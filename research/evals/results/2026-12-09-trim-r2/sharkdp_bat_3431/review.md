Important: 2, Nit: 3, Pre-existing: 0

I'd request changes. The PR copies the grammar in as a loose file when the repo's docs say to add it as a submodule, and the copied grammar marks the most common architectures as invalid, including a line in the PR's own test file.

### Important

**1. The grammar is copied in by hand when a Git repository for it exists, and nothing records where it came from or under what license**
- `assets/syntaxes/02_Extra/RPMSpec.sublime-syntax:1-84` is a hand-placed copy of https://github.com/dreadatour/RPMSpec, which the body cites as its "ref". The `# http://www.sublimetext.com/docs/syntax.html` header suggests it was converted from that repo's tmLanguage.
- `doc/assets.md:11-14`: "Find a Sublime Text syntax for the given language, preferably in a separate Git repository which can be included as a submodule … using `git submodule add <https github link> ./assets/syntaxes/02_Extra/<repo name>`". A tmLanguage-only repo still goes in as a submodule, with the converted file next to it (step 2).
- Files added without a submodule are listed with a reason under "Non-submodule additions" (`doc/assets.md:92-105`). This PR adds no entry there, and the body gives no reason to skip the submodule.
- This matters because `src/assets/build_assets/acknowledgements.rs:15-83` builds bat's acknowledgements from LICENSE/NOTICE files found in the syntax source directories. A bare copied file has no LICENSE next to it, so if upstream's license requires attribution, bat ships the grammar without it.
- The same author's previous syntax PR (#3424, Go modules) did this correctly: `.gitmodules:281-283` adds `assets/syntaxes/02_Extra/Gomod` from `mitranim/sublime-gomod`.
- Fix: add `dreadatour/RPMSpec` as a submodule. Any local changes, such as finding 2, then go through the patch mechanism. Otherwise, add an entry under "Non-submodule additions" that explains why, plus the upstream license.

**2. The `archs` list marks today's common architectures as `invalid`, including in the PR's own test file**
- `assets/syntaxes/02_Extra/RPMSpec.sublime-syntax:30-38` and `:56-64`: after `BuildArch:`, `ExclusiveArch:`, `ExcludeArch:`, `%ifarch` and `%ifnarch`, any token that doesn't match `archs` (`:83`) gets `invalid.spec`.
- `archs` has no `x86_64`, `aarch64`, `armv7hl`, `ppc64le` or `riscv64`. It also has typos copied from upstream: `sparc64armv3l` (two arches run together), `ips` (should be `mips`), and a duplicated `ppc|ppc`.
- Concrete cases, each of which is a valid spec line:
  - `ExclusiveArch: x86_64 aarch64`: both tokens are scoped invalid.
  - `%ifarch x86_64`: invalid.
  - `BuildArch: %{ix86}`: invalid.
- The PR's own test shows it. `tests/syntax-tests/highlighted/RPMSpec/bat.spec:32` renders `%{rust_arches}` (from `ExclusiveArch:  %{rust_arches}`) in `248;248;240`. That's the colour of Monokai Extended's invalid scope; real variables like `%{name}` on line 26 get `255;255;255`.
- `doc/assets.md:65-66` asks contributors to check that the generated highlighting "looks correct", and this line doesn't.
- Fix: add the current arches and let macros (`%{...}`, `%name`) pass through instead of matching `[^\s,]+` as invalid. Simpler still, drop the `invalid.spec` fallback.

### Nits

**3. The `^(Source|Patch)` push context is redundant and can run across many lines**
- `RPMSpec.sublime-syntax:49-53` pushes `keyword.spec` until the next `:`.
- `Source0:` and `Patch1:` are already handled by `:45`, which comes first and wins.
- So this rule only fires on prose. For example, a `%description` line starting `Source code is available at https://…` stays keyword-coloured up to the colon in `https:`. If that line has no colon, it continues into the following lines.
- Fix: delete lines 49-53.

**4. The body doesn't address the inclusion criteria.** `doc/assets.md:9` and `:75-77` require checking "More than 10,000 downloads at Package Control" before proceeding, and the body says nothing about it.

**5. Keyword rules aren't anchored to the start of a line.** `Name:`, `URL:` and `Group:` (`:28-48`) also match inside `%description` prose, e.g. "Set the URL: …". Anchoring them with `^` would fix it.

Lean: -5 lines possible (`RPMSpec.sublime-syntax:49-53`)
