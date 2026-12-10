Important: 1, Nit: 1, Pre-existing: 0

The code is correct and small. Two things I could not check offline: whether Werkzeug's own client also uses `urlsplit(...).hostname` for cookie domains (no Werkzeug source is installed here), and whether the PR was AI-generated (nothing in the diff or body shows it). That second point matters because `pallets/.github/CONTRIBUTING.md:22` says such PRs are "closed on sight… regardless of code quality or correctness."

### Important

**Wrong target branch for a bug fix**
- **Where:** the whole PR (base `base`, from main).
- **Rule:** `pallets/.github/CONTRIBUTING.md:108-109`: "The 'stable' branch is the target for bug and documentation fixes, otherwise the target is 'main'." Lines 30-31 say the same: "To work on a bug or documentation fix, switch to the 'stable' branch."
- **Why it applies:** this PR is a bug fix (issue #6093: IPv6 `SERVER_NAME` and test-client hosts get split on the first `:`). The base is main: `CHANGES.rst:1-4` is the unreleased "Version 3.2.0" section, above the released 3.1.3.
- **The bug exists on stable too:** `host.partition(":")` in `src/flask/app.py:724` and `ctx.request.host.partition(":")[0]` in `src/flask/testing.py:180` (base lines) are old code, not 3.2-only.
- **Ask:** rebase onto `stable` and retarget so the fix ships in 3.1.x.

### Nit

- **No changelog entry.** `CHANGES.rst` is untouched, and the body still carries the template's "Add an entry in CHANGES.rst" comment. `CONTRIBUTING.md:102` makes the entry optional ("a maintainer will write one"). A one-line entry under the stable section after the retarget would still save the maintainer a step.

### Checked and fine
- **`app.py:725-738`:** `urlsplit(f"//{server_name}")` works for every existing case:
  - `"localhost:8080"` → 8080
  - `"localhost:0"` → 0, which `is not None` keeps
  - `"localhost:"` → port `None` → 5000, same as before
  - a non-numeric port still raises `ValueError`, as `int()` did
- **The `t.cast` removal at line 751:** valid, because both `if not host` branches leave `host` as a `str`.
- **`testing.py:180`:** gives the domain `"::1"` for `http://[::1]:8000/`, not `"["`. The new `test_session_transaction_ipv6` would fail on base: the cookie is stored under `"["`, so the next request carries no session and the view returns `"None"`.
- **New `test_run_from_config` case:** covers the `app.run` path.
- **Other `partition(":")` uses:** none left in `src/flask`.

No lines to cut: nothing in the diff is beyond what the fix needs. I would not merge until the PR targets `stable`.
