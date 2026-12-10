Important: 2, Nit: 1, Pre-existing: 0

I wouldn't merge this. It adds one README line: a badge advertising the contributor's own commercial service.

### Important

**Unsolicited promotion of a third-party service run by the contributor**

- `README.md:35`: the new line is `[![Live demo by Demoshell](https://build.demoshell.com/v1/embed/badge.svg)](https://build.demoshell.com/launch?snapshot=demoshell%2Ftui%3Ablack&utm_source=badge)`.
  - **Whose service it is:** the body says "I run the service behind this (Demoshell)" and "the badge carries a small attribution". The link also carries a `utm_source=badge` marketing tag. The change puts the contributor's brand and tracked link in black's main README, right under the documentation link.
  - **No black maintainer controls it:** the badge image, the VM snapshot and the "rebuilds automatically when a new release is published" step all run on `build.demoshell.com`. If that service changes, breaks or shuts down, black's README points users at a dead or altered "black". The maintainers can't check whether what runs there is really the released binary.
  - **The body asks maintainers to "claim that VM"**: that's a pitch for the service, not a docs fix.
  - **No user need is named:** there's no issue, and black already documents a quick way to try it with no install at `docs/getting_started.md:12-19` (`black --code "..."`).
  - **Maintainer history:** cobaltt7 refused additions that weren't worth their upkeep (#5100: "We're not going to add this"), and ichard26 closed a low-value automated PR as "frivolous" (#5089).

  This is the likeliest reason it gets closed.

**Broken Markdown: the badge becomes an H2 heading and the section divider disappears**

- `README.md:35-36`: the badge line sits directly above the existing `---` with no blank line between them. In CommonMark and GitHub Flavored Markdown, a paragraph line followed by `---` is a setext level-2 heading.
  - The badge renders as an `<h2>` with an underline.
  - The `---` divider between "Read the documentation" and "## Installation and usage" (base README lines 35-37) no longer renders as a rule.
  - Line 31 shows the README's pattern: a blank line on both sides of `---`. As submitted, the change breaks the page layout it edits, so it can't merge as written.

### Nit

- `CHANGES.md` is untouched, and the body neither adds an entry nor asks for the `ci: skip news` label. `docs/contributing/the_basics.md:46-49` says CI checks for that entry and asks contributors to "state that" when none is needed. The PR template checklist is also left fully unchecked.
