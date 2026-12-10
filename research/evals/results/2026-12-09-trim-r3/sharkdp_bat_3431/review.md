Important: 2, Nit: 2, Pre-existing: 0

**Important**

**1. Valid architecture lines get the `invalid` scope (they show with a red background)**

`assets/syntaxes/02_Extra/RPMSpec.sublime-syntax:30-38` (`BuildArch|BuildArchitectures|ExclusiveArch|ExcludeArch:`) and `:56-64` (`%ifarch|%ifnarch`) push a context that runs to the end of the line. In that context, any token that isn't in the `archs` list at `:83` is scoped `invalid.spec`. The list is wrong in three ways:

- **Today's most common arches are missing.** `x86_64`, `aarch64`, `armv7hl`, `ppc64le` and `riscv64` aren't in it. So `BuildArch: x86_64`, `ExclusiveArch: x86_64 aarch64` and `%ifarch x86_64` all mark every arch as invalid.
- **Typos.** `sparc64armv3l` is missing a `|`, so neither `sparc64` nor `armv3l` ever matches. `ips` should be `mips`. `ppc|ppc` is a duplicate, and `iseries` should probably be `ppciseries`.
- **Macros aren't recognised.** `%{...}` isn't handled inside the pushed context.

The PR's own fixture shows the last problem. `tests/syntax-tests/highlighted/RPMSpec/bat.spec`, line 14 (`ExclusiveArch:  %{rust_arches}`), renders `%{rust_arches}` as `38;2;248;248;240`. That is Monokai Extended's `invalid` foreground, the same colour `Group.sublime-syntax:26`'s `scope: invalid` produces in `highlighted/EtcGroup/test.group`. So on bat's own openSUSE spec file, a correct line shows as an error, and the regression test locks that in. Fixing it means:

- adding the modern arches;
- fixing the typos;
- adding a `%\{ … \}` / `%name` include to the arch contexts, or dropping the `invalid` fallback.

**2. The syntax is copied in without being a submodule or being documented as a non-submodule addition**

`doc/assets.md:11-14` says to add the syntax "preferably in a separate Git repository which can be included as a submodule." The body says the source is https://github.com/dreadatour/RPMSpec, which is exactly that kind of standalone repo. The PR doesn't add it as a submodule. Instead it copies `RPMSpec.sublime-syntax` into `02_Extra`, but doesn't add the entry `doc/assets.md:92-105` ("Non-submodule additions") keeps for every manual copy (Nim, Rego, SML, Cabal, Lean, Assembly), with the source and the reason it isn't a submodule.

The body also doesn't say:

- whether the file was changed from upstream; if it was, it belongs in "Manual modifications" at `doc/assets.md:79-90`;
- what the upstream license is;
- whether the package meets the inclusion criterion at `doc/assets.md:77` (more than 10,000 Package Control downloads).

A maintainer would ask for either a submodule or the documentation entry.

**Nit**

- `RPMSpec.sublime-syntax:69`: in `%(if|else|endif|define|global|undefine|ifos|ifnos)`, `if` comes before `ifos`/`ifnos` and there's no `\b`. So `%ifos linux` highlights only `%if`, and `%elseif` highlights as `%else` plus plain `if`. Putting the longer alternatives first and adding `\b` fixes it.
- `RPMSpec.sublime-syntax:28-48`: the header keywords aren't anchored to `^`. So a `Name:` or `License:` inside a `%description` paragraph gets keyword colouring.

**Lean**

- `RPMSpec.sublime-syntax:49-53`: the `^(Source|Patch)` push context is dead for every normal `SourceN:`/`PatchN:` line. Line 45's `Source\d*|Patch\d*` matches first at the same position. Removing the block drops 5 lines, unless keeping the file byte-identical to upstream matters more (see Important 2).
- `:83`: the duplicate `ppc|ppc` alternative.

Lean: -5 lines possible

I wouldn't merge as is. The `invalid` scoping (Important 1) shows in the PR's own test fixture, and the asset-provenance rule in `doc/assets.md` isn't followed.
