Important: 2, Nit: 1, Pre-existing: 0

I wouldn't merge this. The likeliest reason to close it is that the service's operator is adding a commercial, tracked link to the project's README. Even setting that aside, the line as written breaks how the README renders.

### Important

**Scope: the PR promotes a third-party commercial service, and the link would ship to PyPI**

1. **`README.md:35`: a vendor-hosted badge and tracking link in Black's own README.**
   - **What's added:** `[![Live demo by Demoshell](https://build.demoshell.com/v1/embed/badge.svg)](https://build.demoshell.com/launch?snapshot=demoshell%2Ftui%3Ablack&utm_source=badge)`.
   - **Who's adding it:** the body says "I run the service behind this (Demoshell)… the badge carries a small attribution". It also offers that the maintainer can "claim that VM". So this asks the project to advertise a vendor, carry its UTM tag, and take on an outside service to keep an eye on.
   - **What the README links today:** the project's own CI, ReadTheDocs, PyPI, coverage, license, downloads and conda-forge badges (`README.md:5-15`). There's also a single ReadTheDocs link. Nothing links to commercial tooling or carries tracking parameters.
   - **It reaches PyPI too:** `pyproject.toml:125` (`fragments = [{ path = "README.md" }, …]`) builds the PyPI long description from the README. The vendor badge, and whatever image `badge.svg` later serves, would ship on every release page.
   - **No feature request behind it:** the PR cites no issue where maintainers asked for an online demo. The body doesn't say why users need this.
   - **How maintainers handle this kind of PR:** in #5100, cobaltt7 turned down a docs addition with "We're not going to add this". In #5089, ichard26 called a PR "frivolous".
   - Basis: read

**Markdown rendering: the badge line turns into a heading**

2. **`README.md:35-36`: the badge is directly followed by `---`, with no blank line between them.**
   - **What happens:** under CommonMark/GFM, a paragraph line immediately followed by `---` is a setext level-2 heading. On GitHub and PyPI the badge would render as a large `<h2>` heading, and the horizontal rule that separated the intro from "## Installation and usage" would be gone.
   - **The README already uses a blank line here:** the earlier `---` at `README.md:31` has blank lines around it.
   - **What I didn't do:** I inferred the rendering from the CommonMark setext rule. My attempt to render the README with markdown-it was denied, so I didn't see the output.
   - Basis: argued

### Nit

1. **No changelog entry, and no request to skip it.**
   - The diff doesn't touch `CHANGES.md`, and the body doesn't ask to skip the changelog.
   - `docs/contributing/the_basics.md:46-48` says: "If you feel your PR does not require a changelog entry, please state that and a maintainer can add the `ci: skip news` label." Without that, the news CI check will fail.
   - Every checklist box in the body is left unchecked, with no comment on any of them.
   - Basis: read
