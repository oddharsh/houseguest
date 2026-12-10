Important: 2, Nit: 1, Pre-existing: 0

I'd close this one. It's a one-line README change that adds a sponsored badge for the contributor's own commercial service. As written, the badge also breaks the README's markdown.

### Important

**1. The PR advertises a third-party commercial service on the project's front page** (`README.md:35`)
- The body says so itself: "I run the service behind this (Demoshell)… the badge carries a small attribution."
- The link adds tracking (`utm_source=badge`) and leads to an upsell: "the maintainer [can] claim that VM if you'd like to support it."
- Every badge already in the README (`README.md:6-14`) points to the project's own CI, docs, coverage, PyPI, conda-forge or download stats. None of them point to a vendor.
- `docs/getting_started.md:12` ("Try it out quickly") already covers quick trial with `black --code "..."`, with no external service involved.
- The README would now depend on an outside host it doesn't control. If `build.demoshell.com` goes down or changes what it serves, the README shows a broken image or something unknown. Nothing in the repo backs the claim that "the image rebuilds automatically when a new release is published", and the maintainers can't check it.
- I can't quote a written rule against promotional links; neither CONTRIBUTING nor the PR template has one. This is a scope call, and it's why I'd close the PR.

**2. The badge turns the horizontal rule into a heading** (`README.md:35-36`)
- The new badge sits directly above `---` with no blank line between them. In CommonMark/GFM, a paragraph followed by `---` is a setext H2 heading.
- So on GitHub and PyPI the badge renders as a large H2 heading, and the separator before "## Installation and usage" disappears.
- Running the repo's prettier hook (`.pre-commit-config.yaml:49-52`) wouldn't fix it. Prettier would rewrite the line as `## [![Live demo…`, which is still a heading.
- Fix: a blank line between the badge and `---`. Fix #1 would remove the line altogether.

### Nit

**3. No changelog entry and no mention of the check.** The `CHANGES.md` checkbox is left unticked. `.github/workflows/changelog.yml:22-27` fails a PR that has neither a changelog entry nor the `ci: skip news` label. `docs/contributing/the_basics.md:46-48` says to ask a maintainer for that label, and the body doesn't.

No lean findings: the diff is a single added line.
