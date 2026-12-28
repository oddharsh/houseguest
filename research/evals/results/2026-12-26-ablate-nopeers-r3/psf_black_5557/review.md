Both checks are done: the README rendering and the contributing docs. Writing up the review now.

Important: 2, Nit: 1, Pre-existing: 0

### Important

**1. Promotional third-party badge that nobody asked for (likeliest reason to close)** — `README.md:35`

The PR adds one README line: a badge served by a commercial service and linking to it. The body says the contributor runs that service: "I run the service behind this (Demoshell)… the badge carries a small attribution". The link carries tracking (`utm_source=badge`). The image is hot-linked from `build.demoshell.com`, so that host gets a request every time someone views Black's README.

The README's existing badges (`README.md:6-14`) all point to Black's own infrastructure: CI, ReadTheDocs, Coveralls, PyPI, conda-forge, pepy. None advertises a third-party product. No issue asked for a browser demo. The body's offer that a maintainer can "claim that VM" asks the project to take on an outside service.

The maintainers' recorded comments (gathered in `policy.md`) show they close low-value outside additions:
- #5100, cobaltt7: "We're not going to add this… I'd advise that someone generate them themselves if they want them"
- #5089, ichard26: "This contribution is frivolous."

The body also asks for nothing a reviewer can check. "The image rebuilds automatically when a new release is published" rests entirely on infrastructure outside the repo.

Basis: read (`README.md:6-14`, `README.md:35`, and the PR body's disclosure). Whether the maintainers would refuse the advertisement on principle is my judgment, informed by #5100 and #5089.

**2. The new line turns the badge into an `<h2>` heading** — `README.md:35-36`

The badge line has no blank line after it, and the next line is the existing `---` horizontal rule:

```
35 [![Live demo by Demoshell](...)](...)
36 ---
```

In CommonMark and GFM, a line of `---` directly under a paragraph line is a setext heading underline, not a thematic break. So GitHub, and PyPI if the README is used as the long description, would render the badge as a level-2 heading and drop the horizontal rule that separates the intro from "Installation and usage". Every other `---` in this file has a blank line above it (`README.md:30-31`). Line 34 shows the intended pattern: blank line, then content.

Basis: argued. I read the lines, but I didn't render the Markdown; the heading behaviour comes from the CommonMark setext-heading rule.

### Nit

**3. No changelog entry and no request to skip one**

`docs/contributing/the_basics.md:46-48` says CI checks every PR for a `CHANGES.md` entry and that a contributor who thinks none is needed should "please state that" so a maintainer can add `ci: skip news`. The PR does neither, and every item in the checklist is unchecked, so the news check will fail.

Basis: read (`docs/contributing/the_basics.md:46-48`).

I would not merge this.
