Important: 2, Nit: 1, Pre-existing: 0

I wouldn't merge this. The whole diff is one added line in `README.md`. It puts a badge into Black's README that promotes the contributor's own commercial service, and the line is also placed so that it breaks the page layout.

### Important

**1. The badge advertises the author's own commercial service, and a third party controls what it shows**
`README.md:35` adds:
```
[![Live demo by Demoshell](https://build.demoshell.com/v1/embed/badge.svg)](https://build.demoshell.com/launch?snapshot=demoshell%2Ftui%3Ablack&utm_source=badge)
```
- **Who benefits:** The body says "I run the service behind this (Demoshell)" and "the badge carries a small attribution". The link also has a `utm_source=badge` tracking parameter. In practice it is a referral ad for the author's company, placed in the first screen of a PSF project's README.
- **Who controls the content:** Demoshell hosts both the image (`badge.svg`) and the VM snapshot (`demoshell/tui:black`). Demoshell can change the badge's text or image at any time, and PSF maintainers can't see or check which binary the snapshot runs. The claim that it "rebuilds automatically when a new release is published" can't be checked from the repo.
- **No user need behind it:** No issue asks for an in-browser demo, and no doc in the repo mentions a playground (a grep of `*.md` for playground, vercel, or "in the browser" finds nothing).
- **Asks maintainers for upkeep:** "the maintainer [can] claim that VM if you'd like to support it". If the author stops running it, the link breaks.

The maintainers have closed low-value drive-by PRs before: ichard26 on #5089, "This contribution is frivolous", as quoted in `policy.md`. A self-promotional README badge is the likeliest reason this PR gets closed.

Basis: argued. The quotes from the diff and the body are read. That the maintainers would refuse third-party promotion is inferred, because no written rule in the repo covers adverts.

**2. The badge line turns into a heading and the horizontal rule disappears**
In `README.md:35-36`, the new badge line comes directly before the existing `---`, with no blank line between them. Under CommonMark's setext-heading rule, a paragraph line followed by `---` is an H2 heading. So GitHub would show the badge as a `<h2>`, and the section-separating rule that was there before (base lines 34-35: blank line, then `---`) would be gone. The fix is a blank line after the badge. That fix only matters if finding 1 doesn't close the PR first.

Basis: argued. I read the README lines, but couldn't render the file (Bash was denied), so the setext behaviour comes from the CommonMark spec rule rather than rendered output.

### Nit

**3. The changelog check will fail, and the body doesn't ask to skip it**
`.github/workflows/changelog.yml:26-27` fails the PR unless `CHANGES.md` has an entry with this PR's number or the PR has the `ci: skip news` label. `docs/contributing/the_basics.md:46-48` says: "If you feel your PR does not require a changelog entry, please state that and a maintainer can add the `ci: skip news` label". The body does neither, and every checklist box is left unchecked without comment.

Basis: read.
