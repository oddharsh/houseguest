Important: 2, Nit: 1, Pre-existing: 0

### Important

**1. Promotional third-party link in the project README (likeliest reason to close)**

- **Where:** `README.md:35`
- **What it adds:** a badge reading "Live demo by Demoshell". It links to `build.demoshell.com/launch?...&utm_source=badge`, and the image is served from `build.demoshell.com/v1/embed/badge.svg`.
- **Who benefits:** the body says "I run the service behind this (Demoshell)" and that "the badge carries a small attribution". It also says "The demo page also allows the maintainer to claim that VM". So this is a commercial service's own author asking to put a tracked referral link into psf/black's README.
- **Why a maintainer would object:**
  - The README is also shown on PyPI.
  - Black would be endorsing a hosted service it doesn't control.
  - The project would depend on an outside host serving an image and running a VM indefinitely.
  - The `utm_source=badge` parameter turns black's visitors into referral traffic for Demoshell.
- **No user need given:** neither the body nor any issue names a black user who needs a demo in the browser. The project already points people to its docs right above this line (`README.md:33`), and black needs no setup beyond `pip install black`.
- **Maintainer precedent:** in #5100 cobaltt7 rejected an addition that added nothing to the project ("We're not going to add this…"), and in #5089 ichard26 called a low-value PR "frivolous". Both are in `policy.md`.
- **Accuracy:** the body says the demo runs "the actual binary". Black is a Python package, not a binary, which suggests the text is boilerplate reused across many projects. The PR template checklist is also left entirely unticked.

**2. The new line turns the badge into a heading and deletes the horizontal rule**

- **Where:** `README.md:35–36`
- **The case:** the badge line sits directly above the existing `---` with no blank line in between. In CommonMark, a line of text followed by `---` is a setext level-2 heading.
- **Result on GitHub and PyPI:**
  - The badge renders as an `<h2>`.
  - The rule that separates the intro from "## Installation and usage" disappears.
  - Prettier, which the repo runs on markdown, would rewrite it as `## [![Live demo…]…]`, which keeps the heading in place.
- **Where it would land if kept:** the 14 other badges sit in the centred `<p align="center">` block at `README.md:5–15`, not on their own line under the docs link.

### Nit

- **No changelog entry and no request to skip it.** `docs/contributing/the_basics.md:46–48` says CI checks `CHANGES.md` for an entry, and that if the PR doesn't need one you should "please state that" so a maintainer can add `ci: skip news`. The body does neither.

Lean: -1 line possible (the only added line, `README.md:35`, does nothing for the project and can be dropped).

I would not merge this. I'd close it as an unsolicited promotion for a third-party service.
