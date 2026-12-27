Important: 2, Nit: 1, Pre-existing: 0

I wouldn't merge this. It's a one-line README change, so both blocking findings are about what it adds, not about code.

## Important

### Unrequested promotion of a third-party service

**1. A vendor badge with a tracking link at the top of the README, which also becomes the PyPI page.** `README.md:35` adds `[![Live demo by Demoshell](https://build.demoshell.com/v1/embed/badge.svg)](https://build.demoshell.com/launch?snapshot=demoshell%2Ftui%3Ablack&utm_source=badge)`.
- The body says outright: "I run the service behind this (Demoshell)… the badge carries a small attribution." It also asks the maintainer to "claim that VM." So the PR's main effect is advertising and lead generation for the author's product. It doesn't fix or document anything in Black.
- The link carries `utm_source=badge`, which is referral tracking for the vendor.
- The badge image is served from `build.demoshell.com`, so the vendor controls what appears at the top of Black's README and can change it at any time.
- `pyproject.toml:125` (`fragments = [{ path = "README.md" }, { path = "CHANGES.md" }]`) builds the PyPI long description from README.md. The ad and tracking link would therefore ship on Black's PyPI page with every release, where a later revert can't remove them from releases already published.
- No issue asks for this, and the body links none. The maintainers have already turned down drive-by additions like this: #5100 (cobaltt7: "We're not going to add this… I'd advise that someone generate them themselves if they want them") and #5089 (ichard26: "This contribution is frivolous").
- Basis: read (README.md:35, pyproject.toml:125, the body, and the maintainer comments quoted in policy.md).

**2. The body's claims about the demo can't be checked and promise nothing Black can rely on.**
- It says "the actual binary inside an emulated Linux VM… The image rebuilds automatically when a new release is published" and "Otherwise I'll keep taking care of it."
- Nothing in the repo or the PR backs this up: there's no release hook, workflow, or config in the diff that would trigger a rebuild.
- If the service stops rebuilding or shuts down, Black's README and its released PyPI pages are left pointing at a stale Black version or a dead link. That would be the maintainers' problem, not the vendor's.
- Black's docs don't mention any online demo or playground (a search of `*.md` for playground/vercel/online finds nothing relevant), so this isn't replacing an outdated link the project already endorses.
- Basis: argued. The step I inferred is that the external service won't reliably rebuild or stay online; I can't see the service from here.
- Holds if: Demoshell's rebuild-on-release and long-term hosting are not guaranteed by anything the Black maintainers control.

## Nit

**The changelog check will fail, and the PR doesn't ask for the skip label.**
- `.github/workflows/changelog.yml:24-27` fails any PR that has no `CHANGES.md` entry unless it carries the `ci: skip news` label.
- `docs/contributing/the_basics.md:46-48` says: "If you feel your PR does not require a changelog entry, please state that and a maintainer can add the `ci: skip news` label."
- The body leaves all four checklist boxes unticked and never makes that request. The PR template also asks contributors to tick items that don't apply.
- Basis: read.

One more problem with the change itself: the new line has no blank line before the existing `---`, so Markdown reads it as a setext H2 heading. The badge would render as a heading and the horizontal rule would disappear. I haven't listed this as a finding because the repo's prettier pre-commit hook (`.pre-commit-config.yaml:49-53`, which covers markdown) would flag it.
