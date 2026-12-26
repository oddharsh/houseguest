Diff read, and I've checked the README and how the docs and packaging use it. Writing up the review now.

Important: 2, Nit: 1, Pre-existing: 0

### Important

**1. The PR's only content is an ad for the contributor's own service, with tracking on the link and the service's branding on the badge.** `README.md:35` adds `[![Live demo by Demoshell](https://build.demoshell.com/v1/embed/badge.svg)](https://build.demoshell.com/launch?snapshot=demoshell%2Ftui%3Ablack&utm_source=badge)`.
- The body says so itself: "I run the service behind this (Demoshell)… the badge carries a small attribution… the maintainer [can] claim that VM if you'd like to support it."
- Nobody asked for it. There's no linked issue, and the project already covers "try it quickly" in `docs/getting_started.md:12-19` ("## Try it out quickly … `black --code "x =   {  'a':1,'b':2 }"`").
- It gives a third party a permanent spot in the README of a PSF project. The `utm_source=badge` parameter sends traffic data to that party. The image is served from their domain, so they can change what it shows at any time.
- The README isn't only shown on GitHub. `pyproject.toml:125` (`fragments = [{ path = "README.md" }, { path = "CHANGES.md" }]`) builds the PyPI long description from it, so the ad would also appear on black's PyPI page with every release.
- Maintainers here have turned down unrequested, low-value PRs before: in the policy sweep, `#5089` ichard26 wrote "This contribution is frivolous", and `#5100` cobaltt7 wrote "We're not going to add this."
- No change to the PR fixes this. I'd close it.

Basis: read. The `README.md:35` diff line, `pyproject.toml:125`, `docs/getting_started.md:12-19`, and the PR body all quoted above.

**2. With no blank line before `---`, the badge renders as a large heading and the divider disappears.** The new badge line at `README.md:35` sits directly above the existing `---` at `README.md:36`. CommonMark treats a paragraph line followed by `---` as a setext H2 heading. So on GitHub and PyPI the badge becomes an `<h2>`, and the horizontal rule between the docs link and "## Installation and usage" is lost. Every other block in this part of the file has a blank line around it (`README.md:31-34`).

Basis: argued. The file contents are read from `README.md:33-38`, but I didn't run a renderer. The step I'm relying on is the CommonMark setext-heading rule.

### Nit

- **The checklist is unticked and there's no changelog entry or skip request.** The PR template says "If any of the following items aren't relevant for your contribution, please still tick them". `.github/workflows/changelog.yml:22-27` fails unless `CHANGES.md` has an entry or a maintainer adds the `ci: skip news` label, and the body asks for neither. Basis: read (`.github/PULL_REQUEST_TEMPLATE.md`, `.github/workflows/changelog.yml:24-27`).

I would not merge this.
