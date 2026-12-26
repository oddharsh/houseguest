Important: 3, Nit: 1, Pre-existing: 0

**Important**

**1. The syntax file is copied in by hand when it should be a submodule, and the copy isn't documented** (`assets/syntaxes/02_Extra/RPMSpec.sublime-syntax`, the whole file)
- `doc/assets.md:11-14` asks contributors to "Find a Sublime Text syntax for the given language, preferably in a separate Git repository which can be included as a submodule … using `git submodule add <https github link> ./assets/syntaxes/02_Extra/<repo name>`".
- The body names exactly such a repository ("ref: https://github.com/dreadatour/RPMSpec"). The PR pastes a 66-line file instead.
- `doc/assets.md:92-105` keeps a "Non-submodule additions" list that gives the reason for each hand-added file (Nim, Rego, SML, Cabal, Lean). The diff doesn't touch `doc/assets.md`, so this copy has no recorded origin or reason.
- The nearest peer, Go modules (#3424, listed in the CHANGELOG line just above this one), went in as a submodule: `.gitmodules:282` has `path = assets/syntaxes/02_Extra/Gomod`.
- A submodule also carries the upstream LICENSE into `src/assets/build_assets/acknowledgements.rs:15` ("Looks for LICENSE and NOTICE files in `source_dir`"). A loose file brings no license, so any attribution upstream requires is dropped.
- To fix: add the repo as a submodule, or explain why that isn't possible, add a "Non-submodule additions" entry, and list the hand edits under "Manual modifications".
- Holds if: dreadatour/RPMSpec ships a usable `.tmLanguage` or `.sublime-syntax` file and a license. I couldn't fetch it offline.
- Basis: argued. The doc rules and the peer are read; the upstream repo's contents and license are inferred.

**2. Architecture names are marked invalid for nearly every current architecture and for every macro** (`assets/syntaxes/02_Extra/RPMSpec.sublime-syntax:12-20`, `:38-45`, `:64-65`)
- Inside `BuildArch|BuildArchitectures|ExclusiveArch|ExcludeArch:` and `%ifarch|%ifnarch`, the only rules are `include: archs` and then `'[^\s,]+'` with scope `invalid.spec`. So any token the `archs` regex misses is marked invalid.
- The `archs` regex at `:64` has no `x86_64`, `aarch64`, `ppc64le`, `riscv64` or `armv7hl`. It also has typos:
  - `sparc64armv3l` is missing a `|`, so neither `sparc64` nor `armv3l` matches.
  - `ips` should probably be `mips`.
  - `ppcpseries` looks like two names run together.
  - `ppc` appears twice.
- Concrete cases: `BuildArch: x86_64`, `ExclusiveArch: x86_64 aarch64` and `%ifarch %{ix86} x86_64` all get `invalid.spec`. These lines appear in most real spec files.
- Macros are hit too, because this context has no `%{` rule. The PR's own fixture shows it:
  - `tests/syntax-tests/highlighted/RPMSpec/bat.spec:33` renders `%{rust_arches}` as `38;2;248;248;240`, which is Monokai's foreground colour for `invalid`.
  - Every other `%{…}` in that file renders as `255;255;255` (`variable.other`).
  - So the regression test locks in this mis-highlighting.
- Basis: read.

**3. A line starting with "Source" or "Patch" with no colon turns the rest of the file into keyword colour** (`assets/syntaxes/02_Extra/RPMSpec.sublime-syntax:31-35`)
- The rule is `match: ^(Source|Patch)`, which pushes a context with `meta_scope: keyword.spec`. Its only exit is `match: ':'`, and it has no `$` pop.
- `Source0:` and `Patch1:` never reach this rule: the earlier rule at `:27` (`…Source\d*|Patch\d*…):`) matches at the same position and comes first.
- So the rule only fires on lines like `Patches from upstream are applied.` or `Source code for the frobnicator.` in a `%description` block.
- Everything after such a line, across lines and including `%{name}` and `%files`, is then scoped `keyword.spec` until the next `:` anywhere in the file.
- Deleting the rule fixes it and loses nothing (see Lean below).
- Basis: read. Rule order at `:27` vs `:31` and the push/pop at `:31-35` are the lines quoted.

**Nit**

- The header-keyword patterns at `:10`, `:21`, `:23`, `:25`, `:27` and `:29` have no `^` anchor and no `\b`. So `Name:`, `URL:` or `Requires:` in the middle of a `%description` line is coloured as a header, and so is the tail of `XName:`. Anchoring them with `^` like `:31` and `:49` would fix it. Basis: read.

**Lean**

Delete `:31-35`, the `^(Source|Patch)` push. The `:27` rule already covers `Source\d*:` and `Patch\d*:`, and the push is the cause of finding 3. Also drop the second `ppc` in `:64`.

I wouldn't merge this as it stands. Bash was denied in this session, so I didn't build bat or run the syntax tests; every finding comes from reading the files.

Lean: -5 lines possible
