Task: review psf/black PR adding a Demoshell badge. Done: read the diff, body, policy sweep, README, and `docs/getting_started.md`. Next: nothing, findings below.

**Important: 2, Nit: 1, Pre-existing: 0**

### Important

**1. The PR advertises the contributor's own hosted service in the README's top section, and nobody on the project asked for it.**
- The diff adds one line at `README.md:35`. It loads an image from `build.demoshell.com` and links to a launch URL that carries `utm_source=badge`. The body says: "Disclosure: I run the service behind this (Demoshell)" and "the badge carries a small attribution."
- Here's what it does in practice. Every README view on GitHub (and on PyPI, if the README feeds the long description) fetches an image from a server the PSF doesn't control. It also sends click attribution back to a commercial product. If demoshell.com changes the image or goes down, black's README shows whatever it serves, or a broken image, right above "Installation."
- The project already has its own low-friction way to try black: `docs/getting_started.md:12-19` ("Try it out quickly", `black --code ...`). The PR doesn't mention it.
- There's precedent for this kind of rejection. In #5100 cobaltt7 closed an unrequested addition with "We're not going to add this," and in #5089 ichard26 called a tooling-driven PR "frivolous." No CONTRIBUTING rule bans promotional links, so I'm not citing a rule. I'd still close this one as an unsolicited third-party integration. The body's offer to let the maintainer "claim that VM" reinforces that.

**2. The new line turns the badge into an H2 heading and removes the horizontal rule.**
- At `README.md:35-36`, the badge line sits directly on top of `---` with no blank line between them. In CommonMark and GFM, a paragraph followed by `---` is a setext level-2 heading.
- So GitHub renders the badge as an `<h2>`, and the separator the README had before "Installation" (the `---` on line 36, paired with the one on line 31) disappears.
- If the change survived, the fix is a blank line between the badge and `---`. The contributor evidently never looked at the rendered README.

### Nit

- The body claims "It's the actual binary" and "The image rebuilds automatically when a new release is published," but nothing in the PR lets a reviewer check either claim. The checklist is also left entirely unticked, with no note on whether `CHANGES.md` applies.

Lean: -1 line possible (the whole diff). This PR doesn't need to exist, and `docs/getting_started.md` already covers the try-it-fast path.

I wouldn't merge.

---

**Teaching note.** The lens here is **docs as the oracle for intent**. The README is the project's public statement of what black is and how to get it, and the maintainers own it. Any line added there also adds a dependency: an external image host is now part of how black's front page renders. When you review a "docs-only" change, ask two questions. Who controls each URL it introduces, and what does the page look like when that host misbehaves? The same shape turns up in the HTML badges at `README.md:6-14`, which all load from CI, PyPI, or shields.io. Those are services the project already depends on for other reasons.

**To check yourself**

Background: Markdown has two heading syntaxes. ATX headings use `#`. Setext headings are a line of text underlined by `===` (H1) or `---` (H2). A line of `---` with a blank line above it is a thematic break, meaning a horizontal rule.

Where to look: compare `README.md:29-31` with `README.md:35-36` and trace what precedes each `---`.

Why does the `---` on line 31 render as a horizontal rule, while the one on line 36 doesn't?

Hint: count the lines between the last text and each `---`.
