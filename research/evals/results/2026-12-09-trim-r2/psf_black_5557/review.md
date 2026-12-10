I've read the diff, the PR body and the contributing docs; here's the review.

Important: 2, Nit: 1, Pre-existing: 0

## Important

### Scope: a third-party commercial promotion on the project's front page

**README.md:35** adds `[![Live demo by Demoshell](https://build.demoshell.com/v1/embed/badge.svg)](https://build.demoshell.com/launch?snapshot=demoshell%2Ftui%3Ablack&utm_source=badge)`. The body says plainly: "Disclosure: I run the service behind this (Demoshell)… the badge carries a small attribution", and adds that the maintainer can "claim that VM if you'd like to support it."

So the change puts a vendor's brand and a marketing link (`utm_source=badge`) in the most visible spot in psf/black's README, just under the ReadTheDocs link. It doesn't touch Black's code, docs or tests.

- **No prior discussion.** Nothing shows the maintainers asked for a hosted demo. `docs/contributing/the_basics.md:5` asks that large changes be discussed in an issue first. That's not strictly about size, but deciding which outside services the project endorses is a maintainer call, not one to make through an unrequested PR.
- **A dependency the project doesn't control.** The badge image and the demo are both served from `build.demoshell.com`. If the service stops, changes hands or is rebranded, the PSF's README shows a broken image or someone else's landing page.
- **Track record.** The maintainers have closed PRs of this kind before: #5089 ("This contribution is frivolous") and #5100 ("We're not going to add this…").

I'd close the PR. If the maintainers want a live demo, they should first agree on it in an issue.

### Rendering bug: the badge line turns into a heading and the horizontal rule disappears

**README.md:35–36**: the new badge line sits directly above the existing `---` with no blank line between them. In CommonMark/GFM, a paragraph line followed by `---` is a setext level-2 heading. So:

- GitHub renders the badge as an `<h2>`.
- The `---` that used to separate this section from `## Installation and usage` no longer draws a rule.

Before the PR, line 34 was blank, so `---` was a thematic break. The repo's prettier pre-commit hook (`.pre-commit-config.yaml:49-52`) would rewrite this as an ATX heading (`## [![Live demo…`) rather than restore the separator, so the formatter doesn't fix it. The fix is a blank line between the badge and `---`, but the scope finding above outweighs this.

## Nit

- **Changelog check.** There's no `CHANGES.md` entry, and the body doesn't ask for the `ci: skip news` label, as `docs/contributing/the_basics.md:46-49` requires. The changelog CI check (`.github/workflows/changelog.yml`) will fail. The PR template checklist is also left unticked, with no line saying which items don't apply.

I wouldn't merge this.

Lean: -1 lines possible (the badge line is the whole change)
