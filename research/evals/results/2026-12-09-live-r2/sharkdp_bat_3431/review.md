I've finished reading the diff, `doc/assets.md` and CONTRIBUTING. Here's the review.

Important: 3, Nit: 2, Pre-existing: 0

### Important

**1. The syntax was vendored as a loose file from a standalone Git repo, and `doc/assets.md` wasn't updated** (`assets/syntaxes/02_Extra/RPMSpec.sublime-syntax`)

- The rule is in `doc/assets.md:11-14`: "Find a Sublime Text syntax for the given language, preferably in a separate Git repository which can be included as a submodule (under `assets/syntaxes`) using `git submodule add …`".
- The body says the source is https://github.com/dreadatour/RPMSpec, which is exactly that kind of separate repo. Yet the file was copied by hand.
- Copying by hand is allowed, but every such case is recorded with its reason under "Non-submodule additions" (`doc/assets.md:92-105`: Nim, Rego, SML, Cabal, Lean, x86 asm). This PR adds no entry.
- It also doesn't say whether the file was converted from upstream's `.tmLanguage` or edited by hand. Either one is a "Manual modifications" entry (`doc/assets.md:79-90`).
- The file has no header naming its source or license. Once it's copied, nobody can diff it against upstream.
- Fix: add it as a submodule. Otherwise, add the assets.md entries and say why a submodule wasn't usable.
- The body also never shows the "Criteria for inclusion" (`doc/assets.md:77`: "More than 10,000 downloads at Package Control") are met. I couldn't check that offline.

**2. Architecture lines mark valid input as `invalid.spec`, and the PR's own snapshot shows it** (`RPMSpec.sublime-syntax:30-38`, `:56-64`, `:83`)

- In the `BuildArch/ExclusiveArch/ExcludeArch` push and the `%ifarch/%ifnarch` push, anything not in `archs` falls through to `[^\s,]+` → `invalid.spec`. Neither push includes the macro rules.
- Case 1: the committed snapshot `tests/syntax-tests/highlighted/RPMSpec/bat.spec` (diff line 122) renders `ExclusiveArch:  %{rust_arches}` with `248;248;240`. That is Monokai's invalid colour, not the `255;255;255` used for every other `%{…}` in the file. The test locks in the bug.
- Case 2: the `archs` regex (`:83`) has typos, so real arch names never match and get marked invalid:
  - `sparc64armv3l` is missing a `|`, so `sparc64` and `armv3l` don't match.
  - `ips` should be `mips`.
  - `ppc` is listed twice.
  - `ppcpseries` is mangled.
- Case 3: the most common modern arches are missing entirely: `x86_64`, `aarch64`, `armv7hl`, `ppc64le`, `riscv64`, `s390x` is present but `loongarch64` isn't. So `BuildArch: x86_64` or `%ifarch aarch64` shows up as an error.
- Fix: add `- include: main`-style macro matching (or at least the `%\{` and `%name` rules) to both pushes, and fix or extend the list. The simplest fix is to drop the `invalid.spec` fallback (`:37-38`, `:63-64`).

**3. `^(Source|Patch)` (`:49-53`) can paint whole paragraphs as keywords**

- It pushes a `keyword.spec` meta_scope that pops only on `:`, and it has no `$` exit.
- Case: a `%description` line starting with "Source code is…" or "Patches from upstream" turns everything after it, across lines, into keyword colour until the next colon somewhere later in the file.
- The `Source\d*:` / `Patch\d*:` alternatives in the rule at `:45` already cover the real tags.
- Fix: delete `:49-53`.

### Nit

- **Unanchored tag rules** (`:28`, `:39`, `:41`, `:43`, `:45`, `:47`): these match mid-line. For example, the description text "see the URL: …" gets `URL:` highlighted as a keyword. Anchoring them with `^` would fix it.
- **Thin test file:** `tests/syntax-tests/source/RPMSpec/bat.spec` has no `%ifarch`, `%else`, `%define`/`%global`, `%changelog` entries (`^\* …` rule, `:80`) or `BuildArch` with a real arch name. So the regressions in Important #2 and #3 wouldn't be caught. One `%ifarch x86_64 aarch64` block and one changelog entry would cover them.

Lean: -5 lines possible (delete `:49-53`, which `:45` already covers).
