Important: 2, Nit: 2, Pre-existing: 0

## Important

### Asset vendoring doesn't follow `doc/assets.md`

**1. `assets/syntaxes/02_Extra/RPMSpec.sublime-syntax:1`: the syntax is copied in as a loose file. It isn't a submodule, its license isn't brought along, and `doc/assets.md` doesn't list it as a non-submodule addition.**
The body names the source: `ref: https://github.com/dreadatour/RPMSpec`. That is a standalone Git repo, and step 1 of `doc/assets.md` covers exactly this case: "Find a Sublime Text syntax … preferably in a separate Git repository which can be included as a submodule … using `git submodule add <https github link> ./assets/syntaxes/02_Extra/<repo name>`".
- The same author's previous syntax PR (#3424, Go modules) followed that step: `.gitmodules:281-283` adds `assets/syntaxes/02_Extra/Gomod` → `https://github.com/mitranim/sublime-gomod`.
- The few vendored loose files that exist (Nim, Rego, SML, Cabal, Lean, Assembly x86_64) are each explained under "Non-submodule additions" in `doc/assets.md:92-105`. This PR adds no such entry and doesn't explain why a submodule wasn't used.
- Licensing gets lost too. `src/assets/build_assets/acknowledgements.rs:15` builds `bat --acknowledgements` from the `LICENSE`/`NOTICE` files in each asset directory. A bare `.sublime-syntax` file has neither, so the upstream author's license never reaches the acknowledgements.
- If the file was edited after conversion, `doc/assets.md` "Manual modifications" asks for that to be recorded as well.

The fix is to `git submodule add https://github.com/dreadatour/RPMSpec assets/syntaxes/02_Extra/RPMSpec`, or else document the loose copy and carry its license.
Holds if: dreadatour/RPMSpec is under a license that needs attribution, or has a usable `.sublime-syntax`/`.tmLanguage` at its root. That is needed for the license point and the submodule route respectively; the missing documentation is wrong either way.

### Highlighting bugs in the new syntax

**2. `assets/syntaxes/02_Extra/RPMSpec.sublime-syntax:83` (`archs`), reached from lines 30-38 and 56-64: common architectures and every macro get marked `invalid.spec`, and the PR's own test fixture shows it.**
Inside `BuildArch`/`ExclusiveArch`/`ExcludeArch:` and `%ifarch`/`%ifnarch`, any token that doesn't match `archs` falls through to `'[^\s,]+' → invalid.spec`. The arch list was copied from 2000s-era upstream and has these problems:
- It has no `x86_64`, `aarch64`, `armv7hl`, `ppc64le`, `riscv64`, `loongarch64` or `i386`-family `%{ix86}`. So `ExclusiveArch: x86_64 aarch64` and `%ifarch x86_64` both render as invalid. That's the most common use of these directives today.
- Macros are flagged too. In the fixture, `tests/syntax-tests/highlighted/RPMSpec/bat.spec:32` renders `ExclusiveArch:  %{rust_arches}` with `%{rust_arches}` in `38;2;248;248;240`. That's the invalid-scope foreground, not the `255;255;255` used for every other `%{…}` in the file. The fixture was regenerated and committed without anyone noticing that a correct spec file is shown as an error, so step 6 of `doc/assets.md` ("make sure that the syntax highlighting looks correct") wasn't done.
- There are typos in the list. `sparc64armv3l` is two arches run together, so neither `sparc64` nor `armv3l` matches. `ips` should be `mips`. `ppc` appears twice. `ppcpseries` is presumably `ppc|pseries`.

At minimum, the arch arm should also accept `%\{…\}` / `%name` macros and the current arch names. Alternatively, drop the `invalid.spec` fallback.

## Nits

- **`RPMSpec.sublime-syntax:49-53`: the `^(Source|Patch)` push rule is dead for real tags and harmful for prose.** `Source0:` is already consumed by line 45, so this rule never fires for a real tag. It does fire for a `%description` line that starts with a word like "Patches", and then pushes `keyword.spec` until the next `:` anywhere in the file, across lines. Delete it (-5 lines).
- **`RPMSpec.sublime-syntax:28-48`: tag patterns aren't anchored to line start.** The same applies to `%(if|else|…)` on line 69, which has no `\b`. So `Name:` or `URL:` inside `%description` text gets highlighted as a tag, and `%iffoo` highlights as `%if`. Use `^(…):` for tags and add `\b` after the directive alternation. `%elif` is also missing.

Lean: -5 lines possible
