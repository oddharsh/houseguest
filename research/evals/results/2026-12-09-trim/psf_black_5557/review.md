I read the diff, the body, README.md, CONTRIBUTING (`docs/contributing/the_basics.md`), `pyproject.toml`, and the pre-commit config. The review follows.

Important: 2, Nit: 1, Pre-existing: 0

## Important

**Third-party promotion in the project's front page**

- `README.md:35`. The badge links to `build.demoshell.com` with a `utm_source=badge` tracking parameter. The body says the author runs Demoshell and that "the badge carries a small attribution". So the PR asks black to advertise the author's commercial service in its main README.
- `pyproject.toml:123-125` sets `fragments = [{ path = "README.md" }, ...]` for the PyPI long description. The ad would therefore also ship on black's PyPI page with every release.
- Nobody asked for this. The PR doesn't link an issue, and the repo has no browser-demo feature request.
- Maintainers have already closed frivolous drive-by PRs: `#5089`, ichard26, "This contribution is frivolous. Please do not file slop PRs using automated tooling." The body's "allows the maintainer to claim that VM" offer adds an upsell.
- Disclosing the conflict of interest is honest, but it doesn't change what the README would carry. This is the likeliest reason the PR gets closed.

**The badge line turns into a heading and deletes the horizontal rule**

- `README.md:35-36`. The new paragraph line sits directly above the existing `---` with no blank line between them.
- In CommonMark and GFM, a paragraph line followed by `---` is a setext level-2 heading. GitHub and PyPI would render the badge as an `<h2>`, and the rule separating the docs link from "Installation and usage" would disappear.
- The pre-commit `prettier` hook (`.pre-commit-config.yaml:49-53`, `types_or: [markdown, ...]`) would rewrite it as `## [![Live demo ...` rather than flag it. CI would fail on a diff, and the "fix" prettier applies is still wrong.
- The fix needs a blank line after line 35. It looks like nobody rendered the change before opening the PR.

## Nit

- **No changelog entry and no skip-news request.** `docs/contributing/the_basics.md:46-48` says CI checks `CHANGES.md` and asks contributors to "state that" a PR needs no entry. The body leaves the template checklist unticked and says nothing, so the news check would go red.

Lean: -1 line possible (the whole diff, since I'd close it rather than merge a fixed version).

I would not merge this.

---

**Lens: docs as the oracle for intent.** For a 1-line docs PR, a rendered preview is the cheapest proof the change works, and it was skipped. The same proof would have caught the setext heading. The README carries more weight than its size suggests, because `pyproject.toml` makes it the PyPI page too.

**To check yourself**

Background: in Markdown, a *setext heading* is the older way to write a heading. You write a line of text, then underline it with `===` (level 1) or `---` (level 2) on the very next line. A `---` only renders as a horizontal rule when a blank line separates it from the paragraph above.

Where to look: `README.md:29-31` at HEAD. There, `Watch the [PyCon 2019 talk]...` is followed by a blank line, then `---`. Compare that with lines 35-36.

Why does line 31 render as a rule while line 36 doesn't, and what is the smallest edit to line 35 or 36 that makes them behave the same?

Hint: count the lines between each `---` and the text above it.
