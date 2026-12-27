Important: 2, Nit: 1, Pre-existing: 0

I would not merge this. I'd close it.

## Important

**Unwanted third-party promotion**

1. **`README.md:35`: the PR adds a commercial service's badge and tracking link to the README.** The new line puts a "Live demo by Demoshell" image on Black's README. It links to `build.demoshell.com/launch?...&utm_source=badge`, so every click is tagged as traffic from the badge. The body says the author runs this service, and that the badge exists as "a small attribution" in exchange for free hosting.
   - **No existing badge is like it.** The current badges (`README.md:5-15`) cover CI, docs, coverage, license, PyPI, conda-forge and downloads. Each one reports on the project itself. None is a vendor ad, and none needs the project to trust an outside party to keep a working copy of Black running.
   - **Nothing in the repo backs the hosting claims.** The body says "the image rebuilds automatically when a new release is published," that it's "the actual binary," and that "I'll keep taking care of it." If the service stops or falls behind on releases, the README would send users to a stale or broken Black under the project's name.
   - **No issue was opened first.** Black's maintainers have turned down unsolicited extras before. In #5100, cobaltt7 wrote "We're not going to add this…" about files nobody had asked for. A README change that advertises a vendor is a decision for the maintainers. It shouldn't arrive as a surprise PR.

   *Holds if:* the maintainers haven't separately agreed to partner with Demoshell. Nothing in the repo or the body suggests they have.

**Broken Markdown**

2. **`README.md:35-36`: the badge line turns into a heading and the horizontal rule disappears.** The new paragraph line sits directly on top of the existing `---`, with no blank line between them. In CommonMark and GitHub-flavored Markdown, a paragraph followed by `---` is a setext H2 heading. So the README would show the badge as an `<h2>`, and the rule that separates the intro from "## Installation and usage" would be gone. The repo's prettier hook (`.pre-commit-config.yaml:49-53`, which runs on markdown) won't fix this. It will just rewrite the line as an ATX `## [![Live demo…]…]` heading, so the result is still wrong.

## Nit

- **No changelog entry, and the body doesn't ask for `ci: skip news`.** `docs/contributing/the_basics.md:44-48` says CI checks `CHANGES.md` for an entry. If your PR doesn't need one, it asks you to "please state that" so a maintainer can add the label. The body leaves the checklist boxes empty and never says either way.
