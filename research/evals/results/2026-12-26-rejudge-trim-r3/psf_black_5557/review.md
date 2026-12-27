Important: 2, Nit: 1, Pre-existing: 0

**Important**

*The project gains nothing from this; it's an ad*

1. **`README.md:35`: the badge advertises the contributor's own commercial service at the top of Black's README, and on PyPI too.** The link has tracking (`utm_source=badge`) and goes to `build.demoshell.com`. The body says "I run the service behind this (Demoshell)" and that "the badge carries a small attribution." It also pitches maintainers to "claim that VM if you'd like to support it."
   - Every other badge in the README (`README.md:5-15`) reports on the project itself: CI, docs, coverage, license, PyPI, downloads, conda. None links to an outside vendor.
   - `README.md` is also the first fragment of the PyPI long description (`pyproject.toml:123-125`, `fragments = [{ path = "README.md" }, ...]`). So the ad would ship with every release.
   - Maintainers have already closed this kind of PR. On #5089, ichard26 wrote: "This contribution is frivolous. Please do not file slop PRs using automated tooling." On #5100, cobaltt7 turned down extra discovery files that didn't serve the project.
   - The demo also adds nothing that's missing. `README.md:46-48` already covers running Black without installing Python.
   - The image is hotlinked from the vendor's domain, so the vendor can change what it shows after merge without any PR.

   I'd close the PR over this.

*Ignores the contributing process*

2. **`docs/contributing/the_basics.md:46-48`: no `CHANGES.md` entry, and no request for `ci: skip news`.** The rule: "Black has CI that will check for an entry corresponding to your PR in `CHANGES.md`. If you feel your PR does not require a changelog entry, please state that and a maintainer can add the `ci: skip news` label." The body does neither, and every checklist box in the template is left unchecked with no explanation. As submitted, the changelog check fails.

**Nit**

- **`README.md:35-36`: the badge line sits directly above `---` with no blank line between them.** In CommonMark that turns the badge paragraph into a level-2 heading and removes the horizontal rule. The README would render a heading made of a badge where the divider was. The repo's prettier hook (`.pre-commit-config.yaml:49-53`) would rewrite this as an explicit `##` heading, which still renders wrong. The fix is a blank line.

I wouldn't merge this. I'd close it. The ad is the reason; fixing the changelog and spacing wouldn't change that.
