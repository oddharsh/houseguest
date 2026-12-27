Important: 0, Nit: 1, Pre-existing: 0
No blocking issues

I couldn't run anything because Bash was denied in this session, and Werkzeug isn't installed under the review tree. Every finding below comes from reading the code.

**What I checked**
- **Scope:** both `.partition(":")` calls in `src/` are covered. A grep for `partition(":")` and `split(":"` in `src/` finds nothing else. The other place `SERVER_NAME` is read (`testing.py:66`, the `http_host` fallback) never splits it.
- **`testing.py:180`:** `urlsplit(ctx.request.host_url).hostname or "localhost"` looks like the way Werkzeug's own `Client` picks the hostname for cookie matching (`url.hostname or "localhost"`). I recalled that from Werkzeug and couldn't open it here. If it holds, the hostname that stores the cookie and the one that reads it back are computed the same way, so the new IPv6 test's round trip should work. `urlsplit` was already imported (`testing.py:9`).
- **`app.py:722-751`:** if `SERVER_NAME` has no port or an empty one (`"localhost"`, `"localhost:"`), `.port` is `None`, so the port still falls back to 5000. `"localhost:0"` still gives 0 through the `is not None` check, and the existing test case covers that. Dropping `t.cast` is fine: `host` is a `str` on every path by line 733, and `t` is still used elsewhere in the module.
- **Changelog:** there's no `CHANGES.rst` entry. The org's CONTRIBUTING.md says one is optional (line 102, "a maintainer will write one"), so that isn't a finding.
- **AI policy:** the org policy closes AI-generated PRs on sight. Nothing in the diff or body shows this PR was AI-generated, so there's no finding there.

### Nits

**`src/flask/app.py:727`: a bad port in `SERVER_NAME` now raises even when the caller passes `port`.**
`sn_port = server_url.port` runs whenever `SERVER_NAME` is set. Before, the port text was only converted with `int()` when no `port` argument was given (the `elif sn_port:` branch). Now `SERVER_NAME="example.com:abc"` or `"localhost:99999"` with `app.run(port=8000)` raises `ValueError` from `urlsplit().port`, where before it started on 8000. That config is already broken for URL building, so this probably doesn't matter in practice. Reading `.port` inside the `elif` would keep the old behavior if you care.
Basis: read (`app.py:724-740` against the removed lines in the diff; Python's `SplitResult.port` raises `ValueError` for a port that isn't an integer or is out of range).

I would merge this.
