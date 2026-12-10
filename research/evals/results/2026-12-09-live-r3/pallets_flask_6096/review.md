Important: 1, Nit: 1, Pre-existing: 0

The code is correct and both new tests would catch a regression. The one blocking item is the PR's target branch, which is an easy fix.

## Important

**1. A bug fix opened against `main` instead of `stable`**
- **Rule:** `pallets/.github/CONTRIBUTING.md` (the org default, copied in the policy docs) says: *"To work on a bug or documentation fix, switch to the "stable" branch"* and *"The "stable" branch is the target for bug and documentation fixes, otherwise the target is "main"."*
- **Evidence:** The body says it "Fixes https://github.com/pallets/flask/issues/6093", so this is a bug fix. But the base is a feature branch: `CHANGES.rst:1-4` opens with `Version 3.2.0 / Unreleased`, which holds feature work like "Drop support for Python 3.9", and `3.1.3` is already released. I can't see the PR's base branch name offline, but the changelog marks this base as `main`, not a 3.1.x stable branch.
- **Fix:** Rebase onto `stable` and retarget the PR. If a changelog entry is added, it goes under the stable section, not 3.2.0. CONTRIBUTING makes the entry optional, so its absence isn't a finding.

## Nit

**1. The title has an unbalanced backtick.** `` # Fix `.partition(":") usage on potential IPv6 addresses `` opens a code span and never closes it, so it renders wrong on GitHub. Suggested title: ``Fix `.partition(":")` on IPv6 hosts``.

## What I checked and found fine

- **`src/flask/app.py:725-738`:**
  - `urlsplit(f"//{server_name}")` is safe. `.port` returns `int | None`, and switching from `elif sn_port:` to `elif sn_port is not None:` is required: otherwise `"localhost:0"` would fall through to 5000. The existing `"localhost:0"` test case covers this.
  - Bad input behaves the same as before. `"localhost:abc"` raised `ValueError` from `int()` and now raises it from `.port`.
  - Dropping `t.cast` is valid because mypy narrows `host` to `str` after the `if not host` branch.
  - `.hostname` lowercases the host, which doesn't matter for binding.
- **`src/flask/testing.py:180`:** `urlsplit` was already imported and used at line 75. The `hostname or "localhost"` fallback matches how werkzeug's `Client` derives the cookie server name, so the store and lookup sides now agree, including on case.
- **Tests:**
  - `[::1]:8080` in `test_run_from_config` fails on the base: `int("::1]:8080")` raises.
  - `test_session_transaction_ipv6` also fails on the base: the cookie is stored under domain `"["`, never matches `::1`, and the view returns `"None"`.
- **AI policy:** The org rule closes "AI-generated PRs and issues" on sight. This body is two terse lines and leaves the template comment untouched. Nothing in the diff or body reads as machine-written, so I have no finding under that rule.

Once it's retargeted to `stable` I'd merge it.
