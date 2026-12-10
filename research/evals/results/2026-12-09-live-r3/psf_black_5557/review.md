I've read the diff, the PR body, the README around the change and the policy sweep. Here's the review.

Important: 2, Nit: 0, Pre-existing: 0

### Important

**1. The PR's purpose is to advertise the author's own commercial service, and it would also land on PyPI.**
- **What it adds:** `README.md:35` adds a badge reading "Live demo by Demoshell". Both the badge image and its link point at `build.demoshell.com`, and the link carries a `utm_source=badge` tracking parameter.
- **What the body says:** "I run the service behind this (Demoshell)… the badge carries a small attribution… The demo page also allows the maintainer to claim that VM." That describes a vendor placement with a sales pitch attached. Nobody filed an issue asking for a live demo.
- **Why PyPI matters:** `pyproject.toml:125` sets `fragments = [{ path = "README.md" }, ...]`, so this README becomes the long description on PyPI. The badge would show up on black's PyPI page too.
- **The project already turns these down:** the maintainer comments in the policy sweep reject this kind of PR. In #5100 cobaltt7 wrote "We're not going to add this…" about unrequested additions, and in #5089 ichard26 wrote "This contribution is frivolous."
- **Third-party risk:** the image is served live from a third party with a tracking parameter, so the vendor controls what black's README displays from then on. The body's claim that "the image rebuilds automatically when a new release is published" can't be checked from the repo.
- **Fix:** close the PR. If maintainers want an in-browser demo, they'd link one they host themselves.

**2. The change breaks the README layout: the badge turns into an H2 heading and the horizontal rule disappears.**
- **Where:** `README.md:35-36`. The badge line is placed directly above the existing `---` with no blank line between them.
- **Why:** in CommonMark, a paragraph line directly followed by `---` is a setext heading underline, not a thematic break. GitHub and PyPI would both render the badge as an `<h2>`, and the separator before "## Installation and usage" would be gone.
- **Who would catch it:** prettier runs in `.pre-commit-config.yaml:49-53` on markdown, but it would keep it as a heading rather than restore the rule. It isn't a lint-caught issue.
- **Fix:** a blank line between the badge and `---`. This is moot if the PR is closed per finding 1.

Would not merge; I'd close this one.
