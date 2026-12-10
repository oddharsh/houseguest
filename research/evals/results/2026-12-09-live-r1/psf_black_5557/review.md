Important: 3, Nit: 1, Pre-existing: 0

I'd close this. The PR is one README line, and that line is an ad for the author's own service. It also changes how the README renders, and it doesn't meet the project's changelog rule.

### Important

**1. It puts a third-party commercial badge with tracking on the project's front page and its PyPI page.** (`README.md:35`)
- The badge says "Live demo by Demoshell". Demoshell hosts both the image (`build.demoshell.com/v1/embed/badge.svg`) and the link target, and the link carries `utm_source=badge`.
- The body says outright that this is an ad: "I run the service behind this (Demoshell)… the badge carries a small attribution". It also pitches a paid upgrade: "allows the maintainer to claim that VM".
- The README isn't only shown on GitHub. `pyproject.toml:125` (`fragments = [{ path = "README.md" }, …]`) builds the PyPI long description from it. Every release from then on would ship a vendor ad on pypi.org/project/black.
- The vendor controls the badge image and the page it opens. They can change what Black's README shows at any time, and the project can't review those changes.
- The project already has its own quick-start: `docs/getting_started.md:12`, "## Try it out quickly" (`black --code …`).
- The body claims "It's the actual binary" and "The image rebuilds automatically when a new release is published". Nothing in the PR backs either claim, and the project can't check them.
- Fix: none on our side. Users who want to try Black should use the existing quick-start section.

**2. A missing blank line turns the badge into a heading and removes the horizontal rule.** (`README.md:35–36`)
- The new line sits directly above the existing `---` with no blank line between them. In CommonMark, a paragraph line followed by `---` becomes a setext H2.
- On GitHub and PyPI the badge would render as a `##` heading, and the separator before "## Installation and usage" would disappear.
- This also breaks the repo's own lint. `.pre-commit-config.yaml:52–53` runs prettier on markdown, and prettier rewrites setext headings as ATX (`## [![Live demo…`), so the pre-commit check fails on this diff.

**3. There's no `CHANGES.md` entry, and the body doesn't ask for the skip label.**
- `docs/contributing/the_basics.md:46–48`: "`Black` has CI that will check for an entry corresponding to your PR in `CHANGES.md`. If you feel your PR does not require a changelog entry, please state that and a maintainer can add the `ci: skip news` label".
- `.github/workflows/changelog.yml:22–27` will fail on this PR.
- The body leaves all four template checklist boxes unchecked and doesn't say why.

### Nit

**4. The title and the diff don't match.** The title says "docs: add link to a live browser demo", but the diff adds a vendor-branded image badge. A docs link would be plain text. The badge is the ad (see finding 1).
