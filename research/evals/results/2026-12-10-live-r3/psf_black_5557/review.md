Important: 2, Nit: 2, Pre-existing: 0

This is an ad for a third-party commercial service with no code change behind it. On a busy day I'd close it.

## Important

**1. The PR adds a promotional third-party badge and tracking link to the project README.**
- **Where:** `README.md:35`. The badge image is served from `build.demoshell.com`, and the link carries `utm_source=badge`.
- **What the body says:** "I run the service behind this (Demoshell)". It also says "the badge carries a small attribution", and the demo page lets "the maintainer to claim that VM if you'd like to support it". So the README of a PSF project would advertise the author's own product and pitch it to maintainers.
- **Why it doesn't fit the README:** every existing link in that header block points to infrastructure Black owns or already depends on: Actions, ReadTheDocs, Coveralls, PyPI, pepy, conda-forge (`README.md:6-14`).
- **Tracking:** the SVG is fetched from the vendor's server every time someone views the README on GitHub or PyPI. Together with the UTM parameter, that gives Demoshell a referral and analytics feed from Black's landing page.
- **Ongoing burden:** maintainers would have to keep watching this link. If Demoshell shuts down, gets sold, or changes what the badge shows, Black's README changes with it.
- **Unbacked claim:** "The image rebuilds automatically when a new release is published" comes with no evidence. If it doesn't, the "live demo" quietly drifts to an old version of Black.
- **Policy:** no CONTRIBUTING rule bans adverts, so this is a maintainer-judgement close, not a rule violation. The closest written precedent is in `policy.md`: on #5089, ichard26 wrote "This contribution is frivolous." Holds if: the maintainers don't want vendor-hosted demos linked from the README. Nothing in the repo shows that they do.

**2. The new line turns into a heading and deletes the horizontal rule.**
- **Where:** `README.md:35-36`. The badge line is followed directly by `---` with no blank line between them.
- **What happens:** in CommonMark and GFM, a paragraph line followed immediately by `---` is a setext H2 heading. The badge renders as a large `<h2>`, and the separator between the intro and "Installation and usage" disappears.
- **CI will flag it:** prettier runs on markdown (`.pre-commit-config.yaml:49-53`, `types_or: [markdown, yaml, json]`) and will rewrite this as an ATX `## [![Live demo…` heading, so the lint job fails as submitted.
- **What it says about the PR:** the author never rendered or linted the one line they changed.

## Nits

- **Changelog:** `docs/contributing/the_basics.md:46-48` says CI checks for a `CHANGES.md` entry, and "If you feel your PR does not require a changelog entry, please state that". The body does neither. All four checklist boxes are left unchecked and none is addressed.
- **Inconsistent style:** the badge is a standalone Markdown image placed outside the existing `<p align="center">` HTML badge block at `README.md:5-15`, so it doesn't match how every other badge in the file is written.

Lean: -1 lines possible (the entire diff).
