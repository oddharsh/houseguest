Writing up the review now: I read the diff, `doc/assets.md`, CONTRIBUTING, and the CHANGELOG, and I have enough for the findings.

Important: 4, Nit: 3, Pre-existing: 0

## Important

**1. The syntax is copied in by hand instead of added as a submodule, and `doc/assets.md` isn't updated to say why.**
- The rule is `doc/assets.md:11-14`: "Find a Sublime Text syntax for the given language, preferably in a separate Git repository which can be included as a submodule (under `assets/syntaxes`) using `git submodule add ...`".
- The PR body itself links that separate repository: `ref: https://github.com/dreadatour/RPMSpec`. Even so, the diff adds a hand-written `assets/syntaxes/02_Extra/RPMSpec.sublime-syntax` with no `.gitmodules` entry.
- Every syntax added without a submodule gets a line under "Non-submodule additions" (`doc/assets.md:92-105`) giving the source and the reason. Nim, Rego, SML, Cabal, and Lean all have one. This PR adds none.
- The file carries no attribution or license header. A reader can't tell whether it was converted from upstream's tmLanguage, edited afterwards, or written fresh.
- Fix: run `git submodule add` against dreadatour/RPMSpec. If that repo only ships a `.tmLanguage`, say so, and add the "Non-submodule additions" line along with any "Manual modifications" entry.

**2. Common architectures, and the usual macro form, get scoped `invalid.spec`. The PR's own fixture shows it.**
- In the `BuildArch|...|ExclusiveArch|ExcludeArch:` push (`RPMSpec.sublime-syntax:12-20`), any token that isn't in `archs` matches `'[^\s,]+'` and is scoped `invalid.spec`. The `%ifarch|%ifnarch` push at lines 38-45 works the same way.
- The `archs` regex at line 64 has no `x86_64`, `aarch64`, `armv7hl`, `ppc64le`, or `riscv64`. Those are the architectures most current spec files name.
- It also has typos that break real names:
  - `sparc64armv3l` is missing a `|`, so neither `sparc64` nor `armv3l` matches.
  - `ips` should be `mips`.
  - `armv4lm` should be `armv4l`.
  - `ppc|ppc` repeats an alternative.
  - `ppcpseries` should probably be `ppc|pseries`.
- Concrete inputs: `ExclusiveArch: x86_64 aarch64` and `%ifarch x86_64` highlight as errors.
- The committed fixture already shows it. `highlighted/RPMSpec/bat.spec` renders `ExclusiveArch:  %{rust_arches}` as `38;2;248;248;240`, which is Monokai's invalid foreground. Every other `%{...}` in that file is `255;255;255`.
- Fix: add the modern arches, fix the typos, and let `%{...}` win before the invalid catch-all. Dropping the `invalid.spec` fallback would delete 6 lines.

**3. Header keywords match anywhere on a line, so prose and shell bodies get keyword colors.**
- The tag rules at lines 10, 21, 23, 25, 27, and 29 have no `^` anchor, unlike the `^(Source|Patch)` and `^%(changelog|...)` rules beside them.
- Concrete inputs:
  - A `%description` line like `Report bugs at the project URL: https://...` colors `URL:` as a keyword.
  - A `%install` line like `echo "Version: 1"` does the same with `Version:`.
- `%(if|else|endif|...)` at line 50 has no `\b`. In `%ifos`, the `if` alternative matches first and leaves `os` uncolored. `%elif` gets half-colored.
- Fix: anchor the tag rules with `^` (`^(Name|Version|...):`) and add `\b` after the macro keywords.

**4. The body doesn't show the inclusion criterion is met.**
- `doc/assets.md:77` makes this the bar: "More than 10,000 downloads at Package Control". CONTRIBUTING.md:66-69 sends syntax PRs to that doc.
- The body only says "closes #2605 / supersedes #2931". It gives no download count for the RPMSpec package. I couldn't check this offline, so it may well pass, but the body should state the number.
- The body also skips why #2931 stalled, which a maintainer will want before reviewing a second attempt.

## Nit

- **Duplicate rule.** `Source\d*|Patch\d*` in the line 27 alternation already covers what the `^(Source|Patch)` push at lines 31-35 matches. Delete the push. (Lean: -5 lines.)
- **Missing space in the CHANGELOG entry.** `CHANGELOG.md:65` has `RPM Spec(` with no space before the parenthesis, and it copies the same typo from line 64.
- **Thin PR body.** "This PR adds syntax definitions ... It also includes tests" restates the Files tab. Also, `*.spec` is shared with PyInstaller (Python) spec files, which will now highlight as RPM. One sentence acknowledging that would answer a question a reviewer is likely to ask.

Lean: -11 lines possible (the 6-line invalid fallback and the 5-line duplicate push).

I wouldn't merge this as is. Finding 2 is visible in the PR's own fixture, and finding 1 goes against the repo's written asset process.

## Teaching note

The lens here is **docs as the oracle for intent** (lens 4). `doc/assets.md` writes down 3 things a syntax PR has to satisfy: the source (submodule or a listed exception), the popularity bar, and the provenance record. That gave me a checklist to review against without relying on taste.

A **test oracle** is the source of truth a test compares output against, independent of the code under test. A syntax fixture is a weak oracle: `update.sh` writes down whatever the syntax produces, and the test then checks that output doesn't change. So it catches regressions but can't catch a wrong first version. Someone has to read the fixture, and step 6 of the asset doc asks exactly that.

**To check yourself**

Background: `tests/syntax-tests/update.sh` regenerates `highlighted/` from whatever the syntax produces right now, and the test only compares future runs against that snapshot. Monokai draws `invalid` scopes in `#f8f8f0` (that's `248;248;240` in the escape codes).

Where to look: in `highlighted/RPMSpec/bat.spec`, compare the escape code on `%{rust_arches}` (the `ExclusiveArch:` line) with the one on `%{name}` two lines up.

If the author fixes the `archs` regex and reruns `update.sh`, what single property of the fixture tells a reviewer the fix worked, and why can't the existing snapshot test catch the original bug on its own?

Hint: ask what the snapshot test compares against, and when that reference was recorded.

Task: review sharkdp/bat PR 3431. Done: findings above. Next: nothing pending unless you want the review turned into a posted comment draft in the outbox.
