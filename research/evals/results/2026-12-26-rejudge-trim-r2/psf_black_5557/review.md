Important: 2, Nit: 1, Pre-existing: 0

I wouldn't merge this. Both blocking issues are on the one line the PR adds.

### Important

**Scope: a commercial vendor link in the project's README and on PyPI**

- `README.md:35` adds `[![Live demo by Demoshell](https://build.demoshell.com/v1/embed/badge.svg)](https://build.demoshell.com/launch?snapshot=demoshell%2Ftui%3Ablack&utm_source=badge)`. It's a badge for a third-party commercial service, and it carries `utm_source=badge` tracking. The body says the author runs that service ("Disclosure: I run the service behind this (Demoshell)"). It also says the badge exists as "attribution" for the free hosting, and it pitches maintainers to "claim that VM".
- The link doesn't stay in the README. `pyproject.toml:123-125` builds the PyPI long description from `README.md` (`fragments = [{ path = "README.md" }, ...]`), so every future release of `black` would show this vendor's badge on PyPI.
- Every other badge in `README.md:5-15` points at infrastructure the project already uses: GitHub Actions, ReadTheDocs, Coveralls, PyPI, pepy, conda-forge. None of them points at a vendor.
- Nothing in the repo backs the body's claim that the image "rebuilds automatically when a new release is published". It depends entirely on the external service. If the service lapses or is never claimed, the README links to a dead or stale demo, and the project has no control over that.
- The maintainers have already turned away low-effort promotional PRs. In #5089, ichard26 wrote: "This contribution is frivolous. Please do not file slop PRs using automated tooling."

**Rendering: the badge turns into a heading and the horizontal rule disappears**

- `README.md:35-36`: the new badge line is followed directly by the existing `---`, with no blank line between them.
- In CommonMark and GFM, a paragraph line followed by `---` is a setext level-2 heading. So the badge renders as an `<h2>`, and the horizontal rule that separated the ReadTheDocs link from "## Installation and usage" is gone.
- That broken layout would show both on GitHub and in the PyPI description, which is rendered from this file (see above).

### Nit

- **No changelog entry, and no request to skip one.** `.github/workflows/changelog.yml:22-27` fails unless `CHANGES.md` has a line with the PR number, or the PR has the `ci: skip news` label. `docs/contributing/the_basics.md:46-48` asks contributors to say when they think no entry is needed. The body leaves every checklist box unchecked and says neither, so the changelog check will fail as submitted.
