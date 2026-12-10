Important: 0, Nit: 3, Pre-existing: 0
No blocking issues

I'd merge this. Both changes are correct and each new test fails without its fix:

- **`app.run`:** with `SERVER_NAME="[::1]:8080"`, the old `partition(":")` gave host `"["`. Now `urlsplit(f"//{server_name}")` gives `"::1"` and port `8080`.
- **Test client:** in `session_transaction`, the session cookie used to be saved under domain `"["`. Werkzeug's client matches cookies against the parsed hostname (`::1`), so the cookie never matched and the new test would read `None`. The new form, `urlsplit(...).hostname or "localhost"`, is the one Werkzeug's own `Client` uses when it stores response cookies.

**Edge cases I checked; none changed for the worse:**
- `"localhost:0"` still gives port 0, because of the `is not None` test.
- `"localhost:"` still falls back to 5000.
- A non-numeric port (`"localhost:abc"`) still raises `ValueError`, from `.port` now instead of from `int()`.
- An out-of-range port now fails earlier with a clearer `ValueError`.
- `.hostname` lowercases the host, which doesn't matter for binding.
- No other `partition(":")` or `split(":")` calls on hosts remain in `src/`.

A CHANGES entry is optional under `pallets/.github/CONTRIBUTING.md:102`, so leaving it out isn't a finding. I found nothing in the PR itself that points to AI authorship, so the AI policy (CONTRIBUTING.md:22) gives no grounds to close it.

### Nits
1. **`src/flask/app.py:751`:** removing `t.cast(str, host)` has nothing to do with the IPv6 fix. Mypy narrows `host` to `str` there with or without this PR, so the cast was already redundant before it. It's harmless, but it's an unrelated cleanup in a bug-fix diff.
2. **PR title:** `` # Fix `.partition(":") usage on potential IPv6 addresses `` has an unclosed backtick and a leftover leading `#`. The body also still holds the template's HTML comment.
3. **Target branch:** `CONTRIBUTING.md:108` says "The 'stable' branch is the target for bug and documentation fixes". This base looks like `main`: `CHANGES.rst` opens with "Version 3.2.0 / Unreleased" and has no 3.1.x section in progress. A maintainer may retarget it or backport it.

Lean: -1 line possible (drop the unrelated `t.cast` removal)
