Important: 2, Nit: 3, Pre-existing: 0

## Important

### Valid RPM lines get highlighted as errors

**1. `assets/syntaxes/02_Extra/RPMSpec.sublime-syntax:12-19, 34-41, 82-84`: `BuildArch:`, `ExclusiveArch:`, `ExcludeArch:` and `%ifarch`/`%ifnarch` mark any token outside the `archs` list as `invalid.spec`.**

The list is from roughly 2005 and has typos:
- `sparc64armv3l` is two arches glued together, so neither `sparc64` nor `armv3l` matches.
- `ips` should be `mips`, `armv4lm` should be `armv4l`, and `Sgi` has the wrong case.
- `ppc` appears twice.
- It has no `x86_64`, `aarch64`, `ppc64le`, `riscv64`, `armv7hl`, or `s390x`-era additions.

The likeliest line in a real spec today, `ExclusiveArch: x86_64 aarch64`, renders as two errors. So does any arch macro, and the PR's own fixture shows it: `tests/syntax-tests/highlighted/RPMSpec/bat.spec:32` prints `%{rust_arches}` in `38;2;248;248;240`. That color is the `invalid` foreground in Monokai Extended (`assets/patches/Monokai-Extended.tmTheme.patch:21-29`; bat's test output drops the red background).

The fixture records the bug as the expected output, so the regression test now protects the wrong behavior. Fix the list and let `%{...}` / `%name` tokens through before the `[^\s,]+` invalid catch-all (or drop the catch-all). Then regenerate the highlighted file.

### Syntax inlined from a standalone repo with no provenance or license note

**2. `assets/syntaxes/02_Extra/RPMSpec.sublime-syntax` (whole file), `doc/assets.md:11-14, 92-105`.**

`doc/assets.md` step 1 asks for a syntax "preferably in a separate Git repository which can be included as a submodule." The body cites one, https://github.com/dreadatour/RPMSpec, but the PR copies the file in and doesn't say why. Every earlier inline syntax (Nim, Rego, SML, Cabal, Lean, Assembly x86_64) has an entry under "Non-submodule additions" naming its source and its reason. This one has none, and nothing records the upstream license.

Submodule syntaxes get their license into `acknowledgements.bin` from the submodule directory. A bare file gets no attribution at all. The body also doesn't show the syntax meets "Criteria for inclusion" (`doc/assets.md:77`, more than 10,000 Package Control downloads). A maintainer will ask for one of two things:
- add it as a submodule, or
- add a `doc/assets.md` entry with the source URL, the license, the reason, and any changes made after conversion.

## Nits

- **`RPMSpec.sublime-syntax:10-30, 45-48`:** none of the preamble tag patterns is anchored to the start of the line.
  - Description prose like "See License: below" or a changelog line containing "URL:" gets keyword highlighting.
  - `^` plus the tag would match how rpm parses tags.
- **`RPMSpec.sublime-syntax:69`:** the alternation lists `if` before `ifos|ifnos`, so `%ifos` highlights only `%if`.
  - `%elif` (rpm 4.15+) isn't listed.
- **`RPMSpec.sublime-syntax:80` and the fixture's empty `%changelog`:** `^\* .*\)$` requires the entry header to end in `)`.
  - The standard header `* Mon Jan 01 2024 Name <mail> - 1.0-1` never matches.
  - The test file has no changelog entries, so nothing covers that rule.

## Lean

`RPMSpec.sublime-syntax:49-53`: the `^(Source|Patch)` push context never wins. `Source\d*:` / `Patch\d*:` on line 45 matches at the same column and comes earlier, so syntect takes it first. The context only fires on malformed tags like `Sourcefoo:`. Delete it.

Lean: -5 lines possible

I wouldn't merge yet. Finding 1 is the closing reason, because the regression fixture now locks the false errors in place.

---

### Teaching note

Finding 1 falls under lens 3 (verification costs more than authoring). Syntax tests in bat are snapshot tests, so the oracle is a person reading the colors once: `update.sh` writes whatever the grammar produces, and from then on the test only checks that output doesn't change. A snapshot can't tell a correct render from a wrong one it recorded. That's why the `%{rust_arches}` error sits in a committed "expected" file.

The same shape shows up anywhere a golden file is regenerated instead of reviewed, for example `tests/snapshots/output/*.snapshot.txt` in this repo, which `tests/snapshots/generate_snapshots.py` rewrites wholesale.

**To check yourself**

Background: a *test oracle* is the source of truth a test compares output against, independent of the code under test. Here the snapshot was produced by the code under test, so it's a regression check rather than an oracle. One way to get a real oracle is to state a property that every valid input must satisfy and check it directly.

Where to look: `tests/syntax-tests/source/` holds example files that are valid in their own language, and the highlighter assigns scopes to every token in them.

What property could bat's syntax tests assert over every source file, with no human review, that would have failed this PR on line 32 of `bat.spec`?

Hint: work out what scope a token in a valid file should never receive.
