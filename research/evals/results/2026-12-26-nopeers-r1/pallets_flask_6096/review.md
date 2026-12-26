Important: 0, Nit: 2, Pre-existing: 0
No blocking issues

I couldn't run anything because Bash was denied in this session. So I read the code instead: `src/flask/app.py:721-751`, `src/flask/testing.py:155-183`, both added tests, `CHANGES.rst`, and the pallets CONTRIBUTING. No step below rests on a run.

**Why the change holds up**
- **`app.run`:** `app.py:725-727` now reads `SERVER_NAME` with `urlsplit(f"//{server_name}")`, so `[::1]:8080` gives host `::1` and port `8080`. The old `.partition(":")` gave host `[` and port `:1]:8080`.
  - Changing `elif sn_port:` to `elif sn_port is not None:` (`app.py:737`) is needed, not cosmetic. `.port` now returns the int `0`, which is falsy. Without the change, the existing case `(None, None, "localhost:0", "localhost", 0)` would fall back to 5000.
  - Malformed ports such as `localhost:abc` still raise `ValueError`, as the old `int(sn_port)` did.
- **`session_transaction`:** `testing.py:180` now passes `::1` as the cookie domain instead of `[`. `test_session_transaction_ipv6` fails without the fix: the cookie would be stored under `[` and not sent on the later `[::1]` request, so the view would return `"None"`.
  - The new line uses `urlsplit(...).hostname or "localhost"`. From memory, werkzeug's `Client` uses the same expression when it stores cookies, so the two now agree. I couldn't open werkzeug here (no installed copy in the repo), so treat that as argued.
- **AI policy:** the org CONTRIBUTING says AI-generated PRs are "closed on sight". Nothing in the diff or the body points to AI generation; it's a short body on the stock template.
- **Lean:** nothing to cut. Each added line is needed. Dropping `t.cast` at `app.py:751` is a small incidental cleanup; I'm assuming mypy narrows `host` to `str` after the `if not host` block (argued, not run).

**Nits**

1. **Bug fix targets `main` instead of `stable`.** `pallets/.github/CONTRIBUTING.md:30-31` says: "To work on a bug or documentation fix, switch to the 'stable' branch". Line 108-109 adds: "The 'stable' branch is the target for bug and documentation fixes". The base's `CHANGES.rst:1` has `Version 3.2.0` unreleased at the top, above the released `3.1.3` (`CHANGES.rst:33-36`), so the base is `main`. A maintainer can retarget it, so this wouldn't hold the merge. Basis: read

2. **No changelog entry, and the body is thin.** `CONTRIBUTING.md:102-103` says "Adding a changelog entry is optional, a maintainer will write one", so this isn't blocking. But the body's only description is "Replace them with alternatives". It doesn't name `app.run` with `SERVER_NAME` or `session_transaction` with an IPv6 `base_url`, the two places a user would see the bug. A one-line entry under 3.2.0 (or 3.1.x if retargeted), such as "Handle IPv6 hosts in `SERVER_NAME` for `app.run` and in `session_transaction`. :issue:`6093`", would save the maintainer that step. Basis: read

I would merge this, ideally after it's retargeted to `stable`.
