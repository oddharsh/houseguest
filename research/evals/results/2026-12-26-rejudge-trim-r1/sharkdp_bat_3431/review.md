Important: 3, Nit: 3, Pre-existing: 0

I'd request changes. Three things hold the merge: the syntax goes against `doc/assets.md` on where it comes from and how to credit it, and it has two highlighting bugs that show up in ordinary spec files. One of those bugs already shows in the highlighted test file this PR commits.

Two limits on this review. The syntax submodules aren't checked out, so I couldn't check them for other `.spec` mappings; the checked-out syntaxes have none. I also couldn't run `bat` or the syntax tests, because the shell was denied. The highlighting findings come from reading the regexes and the committed highlighted output.

## Important

### A. Doesn't follow `doc/assets.md` for adding a syntax

**1. Copied in as a file rather than added as a submodule, and not listed as an exception** (`assets/syntaxes/02_Extra/RPMSpec.sublime-syntax`)
- `doc/assets.md:11-13` asks for a syntax "preferably in a separate Git repository which can be included as a submodule … `git submodule add <https github link> ./assets/syntaxes/02_Extra/<repo name>`".
- The body names exactly such a repo: `ref: https://github.com/dreadatour/RPMSpec`. Yet the PR copies a single `.sublime-syntax` into `02_Extra` and doesn't touch `.gitmodules`.
- Every manual copy in the repo has a reason written under "Non-submodule additions" (`doc/assets.md:92-105`), as Nim, Rego, Cabal and Lean do. This PR adds no entry there and gives no reason in the body.
- The file also has no source or license header, so nothing in the repo credits the upstream author.
- Holds if: dreadatour/RPMSpec is a standalone repo with a license that requires attribution (e.g. MIT). I couldn't check this offline.

**2. Doesn't show it meets the inclusion criterion**
- `doc/assets.md:9` says "**Important:** Before proceeding, verify that the syntax you wish to add meets the criteria for inclusion". The criterion at `:77` is "More than 10,000 downloads at Package Control".
- The body never mentions it.
- Holds if: the RPMSpec package has 10,000 downloads or fewer on Package Control, or isn't listed there.

### B. Highlighting is wrong on common spec input

**3. The architecture list is broken and incomplete, so valid arches and macros show as `invalid`**
- At `RPMSpec.sublime-syntax:12-20` (`BuildArch`/`ExclusiveArch`/…) and `:56-64` (`%ifarch`/`%ifnarch`), any word that isn't in `archs` is scoped `invalid.spec`.
- The `archs` regex at `:66` has these problems:
  - `x86_64`, `aarch64`, `ppc64le`, `armv7hl` and `riscv64` are missing.
  - `sparc64armv3l` is two arches run together (a `|` is missing), so neither `sparc64` nor `armv3l` matches.
  - `ips` should be `mips`.
  - `ppc` appears twice, and `iseries` should be `ppciseries`.
- Inputs that go wrong:
  - `ExclusiveArch: x86_64 aarch64` marks both tokens invalid.
  - `%ifarch x86_64` marks `x86_64` invalid.
- The push context also never includes the `%{…}` macro rule, so any macro value is marked invalid. The committed test output shows this: `tests/syntax-tests/highlighted/RPMSpec/bat.spec:32` renders `%{rust_arches}` as `38;2;248;248;240`, Monokai's `invalid` foreground. Every other `%{…}` in that file renders as `255;255;255`.

**4. `^(Source|Patch)` carries the keyword scope across lines until it meets a colon** (`RPMSpec.sublime-syntax:49-53`)
- The rule isn't tied to the `Source\d*:` / `Patch\d*:` tags, which `:45` already handles. It pushes a `keyword.spec` meta-scope and pops only on `:`, with no `$` exit.
- Input that goes wrong: a `%description` line such as `Patched build of foo for embedded targets` or `Source code browser`. Everything from there to the next `:` anywhere further down the file is coloured as a keyword, across as many lines as it takes.
- Deleting `:49-53` fixes this and loses nothing, because `:45` already covers `Source0:` and `Patch12:`.

## Nits

- `RPMSpec.sublime-syntax:28-47`: the tag rules aren't anchored to the start of a line. `Name:`, `URL:`, `Group:` and the rest get keyword colour anywhere, including inside `%description` text or shell lines such as `echo "Version: 1"`.
- `RPMSpec.sublime-syntax:65`: `^\* .*\)$` only marks changelog headers that end in `)`. Real headers look like `* Mon Jan 01 2024 A <a@b> - 1.0-1`, which ends in the version, so they never match.
- The test file never reaches `%ifarch`, the `archs` list, or any `%changelog` entries. Covering those would have exposed findings 3 and the changelog-header nit.

Lean: -5 lines possible. `RPMSpec.sublime-syntax:49-53` repeats `:45` (finding 4).
