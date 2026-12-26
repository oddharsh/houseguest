I'd merge this once it has a changelog entry. It's a small, correct fix, and the description reads as written by a person.

Important: 1, Nit: 1, Pre-existing: 0

### Important

**1. No `CHANGES.rst` entry, which the PR template asks for.**
- **Rule:** `.github/pull_request_template.md`, which is also the comment block left at the bottom of `pr-body.md`, says: "Add an entry in CHANGES.rst summarizing the change and linking to the issue."
- **What's missing:** the diff touches `src/flask/app.py`, `src/flask/testing.py` and two test files, but not `CHANGES.rst`.
- **Why it matters:** this fix changes behavior users can see. `app.run()` with `SERVER_NAME = "[::1]:8080"` used to crash on `int(":1]:8080")` and now starts the server. `session_transaction(base_url="http://[::1]:8000/")` used to set the session cookie for the host `"["` and now sets it for `::1`. That belongs under "Unreleased" for 3.2.0 (`CHANGES.rst:1-4`) with `:issue:`6093``.
- **Fix:** add one bullet.

### Nit

**1. The title is malformed and the body is thin.**
- The title opens a backtick and never closes it: `` Fix `.partition(":") usage on potential IPv6 addresses ``.
- "Replace them with alternatives" doesn't say what replaced them. One line would do: "`urlsplit(...).hostname` / `.port`, which strip IPv6 brackets."

### Checked and fine

- **Tests fail without the fix:**
  - On base, `"[::1]:8080".partition(":")` gives `int(":1]:8080")`, which raises `ValueError`. The new case at `tests/test_basic.py:1913` catches a regression.
  - On base, `"[::1]:8000".partition(":")[0]` is `"["`, so the cookie never matches and `test_session_transaction_ipv6` gets `"None"`.
- **Existing cases still behave the same after the `sn_port is not None` change:**
  - `"localhost:0"` still gives port 0.
  - `"localhost:"` still falls back to 5000, because `.port` returns `None`.
  - A port that isn't a number still raises `ValueError`, as `int()` did before.
- **No other copies of the pattern:** there are no other `partition(":")` or `split(":")` calls left in `src/flask`, so the PR fixes every instance.
- **`testing.py` mirrors Werkzeug's own cookie host lookup:** `urlsplit(...).hostname or "localhost"` follows how Werkzeug's `Client` finds the cookie host. I couldn't confirm that here because Werkzeug isn't installed in the clone.
  - Holds if: Werkzeug's `_add_cookies_to_wsgi` uses `urlsplit(...).hostname or "localhost"`.
- **Dropping `t.cast(str, host)`:** this looks safe. `host` is narrowed to `str` by the `if sn_host:` / `"127.0.0.1"` branches. I couldn't run mypy offline.

No lean findings. The diff is already about as small as it can be.
