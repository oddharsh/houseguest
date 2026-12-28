Important: 2, Nit: 2, Pre-existing: 0

I'd request changes. The syntax file goes against `doc/assets.md` in how it was added, and it marks common, valid spec lines as `invalid`. The checked-in test fixture shows the second problem.

## Important

### 1. Upstream syntax copied inline instead of added as a submodule, with no attribution or doc entry

- **Where:** `assets/syntaxes/02_Extra/RPMSpec.sublime-syntax:1-66`
- **What the PR does:** The body says the syntax comes from `https://github.com/dreadatour/RPMSpec`, which is a standalone Git repo. The PR copies a converted file into `02_Extra/` instead of linking that repo.
- **The rule it breaks:** `doc/assets.md:11-14` says: "Find a Sublime Text syntax … preferably in a separate Git repository which can be included as a submodule (under `assets/syntaxes`) using `git submodule add <https github link> ./assets/syntaxes/02_Extra/<repo name>`".
- **The documented exceptions don't apply:** `doc/assets.md:92-105` lists every "Non-submodule addition" with a reason (no standalone repo, recursion problems, unwanted sibling syntaxes). None of those reasons fits here, and the PR doesn't add an entry to that list.
- **Same author, other PR:** The Go modules syntax from the same contributor, referenced at `CHANGELOG.md:64`, was added the documented way, as a submodule (`.gitmodules:281-283`).
- **Licence consequence:** `src/assets/build_assets/acknowledgements.rs:15` builds `--acknowledgements` by scanning `LICENSE`/`NOTICE` files under the assets tree. A submodule would bring upstream's LICENSE in automatically. A bare copied file brings nothing, so any attribution upstream requires is silently dropped.
- **What to ask for:** Either `git submodule add` dreadatour/RPMSpec (convert the `.tmLanguage` if needed, per step 2), or list the file under "Non-submodule additions" with a reason and include upstream's licence.

Holds if: dreadatour/RPMSpec's licence requires attribution. The procedural deviation from `doc/assets.md` holds regardless.

Basis: read

### 2. The arch whitelist flags valid architectures and macros as `invalid.spec`, including in the PR's own test

- **Where:** `assets/syntaxes/02_Extra/RPMSpec.sublime-syntax:12-20` and `:38-46`. Both push a context in which any token that isn't in `archs` matches `'[^\s,]+'` and gets `scope: invalid.spec` (`:19-20`, `:45-46`).
- **Modern arches are missing:** The `archs` list at `:65` has no `x86_64`, `aarch64`, `armv7hl`, `ppc64le`, `riscv64` or `loongarch64`. So `BuildArch: x86_64`, `ExclusiveArch: x86_64 aarch64` and `%ifarch aarch64` all highlight their arguments as invalid. Those are among the most common lines in real spec files.
- **Macros are rejected too:** `%{rust_arches}`, `%{ix86}`, `%{arm}` and similar fall through to `invalid.spec`. The PR's own fixture shows it: `tests/syntax-tests/highlighted/RPMSpec/bat.spec`, on the `ExclusiveArch:` line, renders `%{rust_arches}` as `38;2;248;248;240`, which is Monokai's `invalid` foreground. Every other `%{…}` in that file uses the `variable.other` colour `255;255;255`. So the regression test pins a mis-highlight as the expected output.
- **The list itself has typos:** `sparc64armv3l` (two arches glued together, so neither `sparc64` nor `armv3l` matches), `ips` (should be `mips`), `ppc|ppc` duplicated, `ppcpseries`, `Sgi`.
- **What to ask for:** Drop the `invalid.spec` fallback, or let macros through (`%\{[^}]*\}`) and use a current arch list. Then regenerate the fixture.

Basis: read

## Nits

### 3. `^(Source|Patch)` can turn multi-line prose into keyword scope

- **Where:** `RPMSpec.sublime-syntax:31-35`
- **What happens:** The rule pushes `meta_scope: keyword.spec` and pops only on `':'`, not at end of line. Any line starting with `Source` or `Patch` without a colon (for example "Patched to build with newer glibc." in `%description`) stays keyword-coloured until the next colon, which may be several lines later.
- **It's also redundant:** The `Source\d*:` and `Patch\d*:` alternatives at `:27` already handle the real tags.

Basis: argued (I traced how syntect handles the push and pop but didn't run it)

### 4. Tag regexes aren't anchored to line start

- **Where:** `:21`, `:27`, `:29` (e.g. `'(Name|Version|Release|Url|URL):'`)
- **What happens:** Prose in `%description`, or shell in `%install`/`%build`, such as "see URL: https://…" or `echo "Version: $v"`, gets keyword-highlighted mid-line.
- **Fix:** Anchor with `^`, as `:47` and `:49` already do for section headers.

Basis: read

Lean: -5 lines possible (the `:31-35` rule; `:27` already covers it)
