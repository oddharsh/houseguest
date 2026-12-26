Diff and body read. I'm checking the README's rendering and packaging and the changelog rule, then writing up.

Important: 2, Nit: 1, Pre-existing: 0

**Important**

1. **This is an ad for the contributor's own commercial service, put in the README and on PyPI.** At `README.md:35` the diff adds `[![Live demo by Demoshell](https://build.demoshell.com/v1/embed/badge.svg)](https://build.demoshell.com/launch?snapshot=...&utm_source=badge)`. The body says so directly: "Disclosure: I run the service behind this (Demoshell)… the badge carries a small attribution". It also pitches maintainers to "claim that VM if you'd like to support it". A few things make it worse than a normal README link:
   - The link has a `utm_source=badge` tracking parameter, so it exists to measure referral traffic for Demoshell.
   - The README is also the PyPI long description (`pyproject.toml:125`: `fragments = [{ path = "README.md" }, ...]`). The ad would go out on PyPI with every release, not just on GitHub.
   - Black's README badge block (`README.md:5-15`) holds only project-status badges: CI, docs, coverage, license, PyPI, downloads, conda-forge and code style. Nothing there points to a third-party product.
   - Nothing in the repo or body supports "The image rebuilds automatically when a new release is published". If Demoshell stops updating the image or shuts down, Black's README and PyPI page are left with a stale or broken badge pointing at someone else's server.

   Maintainers have already turned down this kind of PR. In #5100 (policy.md:11) the answer was "We're not going to add this", for content that adds nothing the project needs. Fix: close the PR. If maintainers want a browser playground, Black already links its own docs.

2. **No changelog entry, and no request to skip it.** `docs/contributing/the_basics.md:46-48` says: "If you feel your PR does not require a changelog entry, please state that and a maintainer can add the `ci: skip news` label to bypass the check." The diff doesn't touch `CHANGES.md`. The body leaves "Add an entry in `CHANGES.md` if necessary?" unchecked and never asks for the label. The `changelog.yml` workflow (lines 22-27) will fail as a result.

**Nit**

1. `README.md:35-36`: the badge line sits directly above `---` with no blank line between them. Under CommonMark that makes `---` a setext heading underline. The badge renders as an `<h2>` and the horizontal rule between the intro and "Installation and usage" disappears, on GitHub and on PyPI. Prettier is in `.pre-commit-config.yaml:49-53` for markdown and would probably rewrite this as `## [![Live demo…]]`, which keeps the mistake. A blank line after line 35 fixes it, though finding 1 makes that moot.

Lean: -1 line possible (the whole diff).

I wouldn't merge this; I'd close it.
