I've finished the review; the main problem is that the PR adds a link to the author's own service.

Important: 2, Nit: 1, Pre-existing: 0

### Important

**Self-promotion: the README would link to a third-party service the contributor runs**

1. **`README.md:35`**: The only change adds a badge image hosted on `build.demoshell.com` and a link that carries tracking (`?snapshot=demoshell%2Ftui%3Ablack&utm_source=badge`). The body says plainly: "I run the service behind this (Demoshell)… the badge carries a small attribution… the maintainer [can] claim that VM if you'd like to support it."
   - **Reach:** `pyproject.toml:125` uses `README.md` as a fragment of the PyPI long description. So the ad and its tracking link would also appear on Black's PyPI page.
   - **No one asked for it:** No issue requests a browser demo. The project already documents its own quick-try path at `docs/getting_started.md:12-19` ("Try it out quickly", using `black --code "..."`).
   - **Black can't control what it shows:** Both the image and the target are served by the contributor's host, which can change them at any time.
   - **Precedent:** In `policy.md`, maintainers turned down unrequested additions as "We're not going to add this" (#5100) and "This contribution is frivolous" (#5089).

   I'd close it on this alone.
   Basis: read for the link, the disclosure and the PyPI fragment. That the maintainers would close it is argued from the #5100 and #5089 precedents.

**Broken Markdown structure**

2. **`README.md:35-36`**: The new line goes directly above the existing `---` with no blank line between them. In CommonMark, a paragraph followed by `---` is a setext heading. The badge therefore becomes an `<h2>` and the section's horizontal rule disappears, on GitHub and on PyPI alike.
   - The repo's prettier hook (`.pre-commit-config.yaml:49-53`, `types_or: [markdown…]`) would rewrite it as an ATX `## [![…]](…)` heading rather than flag it, so the lint hook won't catch the mistake.
   - **Fix:** add a blank line after the badge (or drop the change, per finding 1).

   Basis: argued. I couldn't run a Markdown renderer here, so the setext parse comes from the CommonMark rule, not observed output.

### Nit

- **`pr-body.md` checklist:** Every box is left unticked. The template (`.github/PULL_REQUEST_TEMPLATE.md`) asks contributors to tick items even when they don't apply. `docs/contributing/the_basics.md:46-47` asks for either a `CHANGES.md` entry or a statement that none is needed, and the body gives neither, so the changelog CI check will fail without the skip label.
  Basis: read.

I wouldn't merge this.
