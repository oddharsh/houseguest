Important: 0, Nit: 2, Pre-existing: 0
No blocking issues

I'd merge this. The fix is small and touches the only two `.partition(":")` calls in `src/` (I grepped, and none are left). Each fix has a test that pins an exact value.

**Nits**

1. **Title has an unbalanced backtick.** The title is ``Fix `.partition(":") usage on potential IPv6 addresses``. The code span is never closed, so GitHub renders the rest of the title as code. Use ``Fix `.partition(":")` usage on IPv6 addresses``.

2. **The body names the fix but not the failure.** "Replace them with alternatives" makes the reviewer read the diff to learn what the alternatives are. One line per site would cover it:
   - `SERVER_NAME = "[::1]:8080"` used to pass host `"["` to `run_simple`; it now passes `"::1"` and port 8080.
   - `session_transaction(base_url="http://[::1]:8000/")` used to store the cookie under domain `"["`.

   The body also doesn't say whether the tests were run. `docs/pallets/.github/CONTRIBUTING.md:100` asks contributors to "ensure all tests pass".

**Things I checked and dropped**

- **`elif sn_port is not None` at `src/flask/app.py:737`.** This change is needed. `urlsplit().port` returns the int `0`, which is falsy, while the old `"0"` string was truthy. The existing `(None, None, "localhost:0", "localhost", 0)` case at `tests/test_basic.py:1912` would catch a regression.
- **Removing `t.cast` at `app.py:751`.** After the `if sn_host:` branch, `host` narrows to `str`, so the cast isn't needed. CI's mypy run is the check here; I couldn't run it offline.
- **Malformed `SERVER_NAME` values.** `"localhost:abc"` raised `ValueError` before and still does, and `"localhost:"` falls back to port 5000 in both versions. `"localhost:70000"` now fails earlier, with a clearer `ValueError` instead of a bind error. That's an improvement, so it isn't a finding.
- **`or "localhost"` in `testing.py:180`.** As far as I remember, Werkzeug's own `Client.run_wsgi_app` uses this same fallback. There was no Werkzeug install in the clone to confirm it, so I left it alone.
- **AI policy.** `docs/pallets/.github/CONTRIBUTING.md:22` says AI-generated PRs are "closed on sight". Nothing in this body or diff reads as machine-written (the typo in the title points the other way), so there's no finding.
- **Changelog.** `CONTRIBUTING.md:102` says a changelog entry is optional.

**Teaching note**

This is lens 1 (find-and-replace) at a small scale. The repeated pattern was "split a host string on the first colon", and the contributor replaced it with "let `urlsplit` parse the authority". That's better than special-casing brackets, because brackets are already part of the URL grammar.

The same idea shows up in `testing.py:75`, which already calls `urlsplit(path)` on the test client's own input. The parser was imported into that file before this PR touched it.

**To check yourself**

Some background first. In a URL, the authority is the `host:port` part after `//`. RFC 3986 requires IPv6 addresses there to be wrapped in brackets because the address itself contains colons. `urlsplit("//" + s)` parses `s` as an authority and gives you `.hostname` (brackets removed, lowercased) and `.port` (an int or `None`).

Now look at `app.py:725-727`, and suppose a user sets `SERVER_NAME = "::1"`, a bare IPv6 address with no brackets and no port.

What does `app.run()` do with that value after this PR, and is that different from what it did before?

Hint: no bracket appears, so `urlsplit` splits on the first `:`. Work out what lands on each side of that colon, then what `.port` does with the right side.
