Important: 2, Nit: 1, Pre-existing: 0

I'd close this one. It's a one-line README change whose real purpose is to advertise the contributor's own hosted service, and it also breaks the markdown.

### Important

**1. The contributor is promoting their own commercial service in the project's front page.** `README.md:35` adds a "Live demo by Demoshell" badge. The image and link both point at `build.demoshell.com`, and the link carries `utm_source=badge`.
- The body says so itself: "I run the service behind this (Demoshell)… the badge carries a small attribution… allows the maintainer to claim that VM if you'd like to support it."
- No issue asked for this, and the PR doesn't change Black at all. Every other badge in the README links to the project's own infrastructure (CI, RTD, PyPI, coveralls, conda-forge). This would be the only one that points at a vendor with tracking.
- The reach is wider than GitHub. `pyproject.toml:123-125` builds the PyPI long description from `README.md`, so the ad would also ship on pypi.org/project/black with every release.
- A maintainer can't check the "rebuilds automatically when a new release is published" claim from the repo. The demo would depend on a third party the project doesn't control. If Demoshell goes away, the README links to a dead page or to whoever owns the domain next.
- The maintainers' comments in `policy.md` show this kind of PR gets closed: ichard26 on #5089 said "This contribution is frivolous. Please do not file slop PRs using automated tooling." Those comments are about AI-generated work, and this diff isn't clearly that. The parallel is that it's an unsolicited change that doesn't help the project.

**2. Wrong markdown: the badge renders as an `<h2>` heading.** The new line at `README.md:35` sits directly above the existing `---` at `README.md:36` with no blank line between them. In CommonMark/GFM, a paragraph line followed by `---` is a setext heading underline. So the horizontal rule is gone, and the badge becomes a level-2 heading between "Read the documentation" and "## Installation and usage". That heading also lands in the PyPI page and in any anchor or TOC generation. Fix: add a blank line before `---`. That doesn't fix finding 1.

### Nit

- `docs/contributing/the_basics.md:46-48` says: "If you feel your PR does not require a changelog entry, please state that and a maintainer can add the `ci: skip news` label." The body leaves every checklist box unchecked and doesn't say this, so the news check will fail. (`CHANGES.md:58` exempts small docs changes, but the contributor still has to say so.)

No lean findings: the whole diff is the one line, and the fix is to delete it.
