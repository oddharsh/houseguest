I'd request changes on this PR: I found two blocking issues and two nits. Nothing was built or run here (shell access was denied), so every finding comes from reading the files.

Important: 2, Nit: 2, Pre-existing: 0

### Important

**1. Wrong highlighting: valid architecture values are styled as errors (`invalid.spec`)**

Instances:

- **The architecture list is missing common names and has broken entries.** `assets/syntaxes/02_Extra/RPMSpec.sublime-syntax:65`, the `archs` regex:
  - It has no `x86_64`, `aarch64`, `ppc64le`, `armv7hl`, `riscv64` or `noarch`-era names other than `noarch`.
  - It has typos: `sparc64armv3l` is two names missing a `|`, `ips` should be `mips`, `ppc` appears twice, and `ppcpseries` and `Sgi` look wrong.
  - Any value the regex misses falls through to `- match: '[^\s,]+'` / `scope: invalid.spec`. That fallback is at `:19-20` for `BuildArch`/`ExclusiveArch`/`ExcludeArch` and at `:45-46` for `%ifarch`/`%ifnarch`.
  - Concrete case: `BuildArch: x86_64`, `ExclusiveArch: x86_64 aarch64` or `%ifarch x86_64` each render the architecture as an error. These are probably the most common values in real Fedora and openSUSE spec files.
- **Macros in architecture lists are also styled as errors.** The same `[^\s,]+` → `invalid.spec` fallback catches `%{...}` macros, because inside the pushed context there's no `include` for the `%\{` rule.
  - The PR's own fixture shows it. `tests/syntax-tests/highlighted/RPMSpec/bat.spec:32` renders `ExclusiveArch:  %{rust_arches}` as `[38;2;248;248;240m%{rust_arches}`.
  - Every other `%{name}` in the same file is `255;255;255`.
  - `248;248;240` is the colour Monokai uses for `invalid`. `Passwd.sublime-syntax:25-26` scopes the shadow-password `x` as `invalid`, and `tests/syntax-tests/highlighted/Passwd/passwd:1` renders that `x` as `[38;2;248;248;240mx`.
  - Likewise `%ifarch %{ix86}` and `BuildArch: %{_arch}` would be flagged.
- A fix would be to include the main context's macro rule (or a `%\{...\}` rule) in both pushed contexts, and to fix and extend the arch list. Dropping `invalid.spec` entirely would be simpler still.

Basis: read

**2. The syntax is copied in as a plain file instead of following `doc/assets.md`'s process for a syntax with its own repo**

- `doc/assets.md:11-14` says: "Find a Sublime Text syntax for the given language, preferably in a separate Git repository which can be included as a submodule (under `assets/syntaxes`) using `git submodule add …`".
- The body names exactly such a standalone repo (`https://github.com/dreadatour/RPMSpec`), yet the PR copies a single file into `assets/syntaxes/02_Extra/` instead.
- When a plain-file copy is used, the repo records it with a reason under "Non-submodule additions" (`doc/assets.md:92-105`). Examples: Nim, "as there was no suitable Git repository"; Rego, "as it is not kept in a standalone repository"; Cabal, "we don't want to include the whole submodule…".
- The PR adds no such entry. It also gives no reason for skipping the submodule, and doesn't say whether the file was edited from upstream. Edits would belong under "Manual modifications" (`doc/assets.md:79-90`).
- Copying the file also loses the upstream license. bat's acknowledgements come from submodule license files, and a copied file has none attached.
- Ask the contributor to either add the submodule, or justify the copy and record it in `doc/assets.md`.

Holds if: dreadatour/RPMSpec is a usable standalone repo containing this syntax (the body cites it as the source). I couldn't check this offline.

Basis: read

### Nits

- **Two keywords can never match.** `RPMSpec.sublime-syntax:51` is `'%(if|else|endif|define|global|undefine|ifos|ifnos)'` with no word boundary.
  - `%ifos` and `%ifnos` always match `%if` first, so they show as `%if` plus plain `os`/`nos`, and the `ifos|ifnos` alternatives never fire.
  - `%elif` (RPM ≥ 4.15) falls through to the generic variable rule at `:58`.
  - Adding `\b` and moving the longer alternatives first would fix it.
  - Basis: read
- **The test fixture doesn't exercise the arch/macro paths that break.** The only arch values in `tests/syntax-tests/source/RPMSpec/bat.spec` are `noarch` and `%{rust_arches}`.
  - The `%{rust_arches}` line already renders as invalid in the committed expected output, so the regression test locks in the bug from finding 1.
  - A line such as `%ifarch x86_64 aarch64` would cover it.
  - Basis: read

### Not checked

- **Inclusion criterion:** `doc/assets.md:77` requires "More than 10,000 downloads at Package Control". Neither the body nor the PR shows that the RPMSpec package meets it, and I couldn't check offline. I'm not holding the merge on this alone, but the maintainer will likely ask.
- **`.spec` clashes:** the submodules aren't checked out, so I couldn't rule out another syntax already claiming `spec`.

On AI policy: the policy sweep found mentions of AI but no contribution rules, so there's nothing to enforce.

I wouldn't merge this as it stands.
