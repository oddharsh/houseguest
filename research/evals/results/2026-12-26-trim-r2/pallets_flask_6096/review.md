I'd request changes, but only for a CHANGES.rst entry. The code fix itself looks correct.

Important: 1, Nit: 1, Pre-existing: 0

### Important

**Missing changelog entry**

- **Where:** CHANGES.rst. The diff changes `src/flask/app.py`, `src/flask/testing.py` and two test files, but no changelog.
- **The rule:** the PR template at `.github/pull_request_template.md:23` says "Add an entry in CHANGES.rst summarizing the change and linking to the issue." The drafted body still has that checklist inside the HTML comment, so it was never filled in.
- **Why it matters:** this is a user-visible bug fix. IPv6 `SERVER_NAME` values in `app.run()` and the cookie domain in `session_transaction()` both behave differently now. The "Unreleased" section of CHANGES.rst lists comparable fixes, such as `:pr:6012`.
- **Fix:** add a line under Version 3.2.0 / Unreleased that links `:issue:6093`.

### Nit

- **`src/flask/app.py:725-727`:** the port in `SERVER_NAME` is now parsed even when `app.run(port=...)` is passed explicitly.
  - Before, with `SERVER_NAME="example.com:abc"` and `port=5001`, the bad port text was never converted to a number and `run()` started fine.
  - Now `urlsplit(...).port` raises `ValueError` at line 727 before the explicit port is checked. The same happens for out-of-range ports like `:99999`.
  - This only affects an already-broken config, so it wouldn't hold the merge. Reading `.port` inside the `elif` would keep the old behavior.

### What I checked and found fine

- **Cookie host in `testing.py:180`:** `urlsplit(ctx.request.host_url).hostname or "localhost"` is the same derivation Werkzeug's `Client` uses for the host when it sends cookies (`_add_cookies_to_wsgi`). So the domain the cookie is stored under now matches the one it's sent back to. Before, an IPv6 host gave the cookie the domain `"["`, so it never matched.
- **The new test fails without the fix:** for `test_session_transaction_ipv6` (`tests/test_testing.py:174`), the old code stored the cookie under `"["`, so the follow-up GET would have returned `"None"`.
- **`sn_port is not None` (`app.py:737`):** this change is needed, not just style. `sn_port` is now an int, so `SERVER_NAME="localhost:0"` would be falsy and fall back to 5000 under the old `elif sn_port:`. The existing `localhost:0` test case covers this.
- **Dropping `t.cast(str, host)` (`app.py:751`):** `host` gets a `str` on both branches of the `if not host` block, so type checkers narrow it without the cast.
- **No other cases left:** I found no other `.partition(":")` or `.split(":")` calls under `src/`.
- **Lowercased hosts:** `.hostname` lowercases the host. Hostnames are case-insensitive and Werkzeug does the same, so nothing breaks.

**AI policy:** the Pallets org `CONTRIBUTING.md` closes AI-generated PRs on sight. Nothing in this diff or body shows AI authorship: the body is short and hand-written, and the change is narrow. It isn't a finding here, but the maintainers enforce that rule strictly.

With the changelog entry added, I would merge.
