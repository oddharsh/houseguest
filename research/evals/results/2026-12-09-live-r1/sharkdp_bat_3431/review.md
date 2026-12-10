Important: 3, Nit: 2, Pre-existing: 0

### Important

**1. The arch list is wrong, so ordinary arch lines show as invalid, and the test file locks one of these errors in.**
Rule: `assets/syntaxes/02_Extra/RPMSpec.sublime-syntax:65` (`archs`). Inside `BuildArch|ExclusiveArch|ExcludeArch` (lines 12–20) and `%ifarch|%ifnarch` (lines 38–46), any token that `archs` doesn't match falls through to `'[^\s,]+'` → `invalid.spec`. Problems in the list:
- `x86_64`, `aarch64`, `ppc64le` and `riscv64` are missing. `ExclusiveArch: x86_64 aarch64` and `%ifarch x86_64` therefore render both arches as invalid, and those are the arches most real spec files name.
- `sparc64armv3l` is two arches fused into one because a `|` is missing, so neither `sparc64` nor `armv3l` matches.
- `ips` is probably `mips`. `iseries` and `ppcpseries` look like typos of `ppciseries` and `ppcpseries`. `ppc` appears twice.
- Macros are never allowed. The `archs` context has no `%\{` include, so `ExclusiveArch: %{rust_arches}` or `%ifarch %{ix86}` is flagged invalid. The PR's own fixture shows this. At `tests/syntax-tests/source/RPMSpec/bat.spec:32`, `%{rust_arches}` is highlighted as `38;2;248;248;240` (highlighted file line 33). Every other `%{name}` in the file gets `255;255;255`, and plain text is `248;248;242`. The only scopes that context can apply are `constant.other` (`190;132;255`) and `invalid.spec`, so this is the invalid colour. The regression test records the bug as the expected output.

Fix: correct the list, add a `- include` for macros inside the arch contexts, and regenerate the highlighted file.

**2. The addition doesn't follow `doc/assets.md`'s process for vendored syntaxes, or address its inclusion criterion.**
- `doc/assets.md:9`: "**Important:** Before proceeding, verify that the syntax you wish to add meets the criteria for inclusion". `doc/assets.md:77`: "More than 10,000 downloads at Package Control". The body doesn't claim the RPMSpec package meets this.
- `doc/assets.md:11-13`: "Find a Sublime Text syntax for the given language, preferably in a separate Git repository which can be included as a submodule". The body cites a standalone repo (https://github.com/dreadatour/RPMSpec) but pastes a file instead of adding a submodule. Every manually vendored syntax gets an entry under "### Non-submodule additions" (`doc/assets.md:92-105`) giving the source and the reason. This PR adds none.
- If the file was edited after conversion, it also needs a line under "### Manual modifications" (`doc/assets.md:79`). The upstream license isn't mentioned either.

Fix: add it as a submodule, or add the `doc/assets.md` entry with the reason and the license. Either way, say in the body how it meets the download criterion.

**3. The `^(Source|Patch)` push leaks keyword scope across lines.**
At `RPMSpec.sublime-syntax:31-36`, a line starting with `Source` or `Patch` pushes `meta_scope: keyword.spec` and pops only at the next `:`, possibly several lines later. Line 27 already handles `Source\d*:` and `Patch\d*:`. When the colon is on the same line, both rules match at column 0 and the earlier rule (line 27) wins. So this push only fires on lines with no colon there, which is exactly where it does harm.

Example: a `%description` paragraph starting "Patched build of foo with\nextra fixes." stays keyword-coloured until some later line contains a colon. Lines starting "Source code ..." behave the same way. Fix: delete lines 31–36.

### Nit

- **The fixture misses many of the rules.** `bat.spec` has no `%ifarch`, `Requires(post):`, `%post`/`%preun` scriptlets, `%define`/`%global`, or `%changelog` entries: `%changelog` is empty, so the `^\* .*\)$` rule (line 62) is never exercised. Adding a few lines for these would make the test catch regressions in about half of the grammar it currently skips.
- **Keyword matches aren't anchored.** Lines 10–29 aren't anchored to the start of the line, so "Project URL: https://…" or "see the License: …" inside `%description` text is coloured as a header keyword. Anchoring with `^` fixes it; the `^(Source|Patch)` rule already does this.

Lean: about 15 lines could go. Lines 31–36 should be deleted (finding 3). The two arch-list push blocks (lines 12–20 and 38–46) are near-copies and could push one named `arch_list` context. The duplicate `ppc` in line 65 can be dropped.

I wouldn't merge this as it stands: findings 1 and 2 need fixing first.
