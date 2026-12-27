Important: 0, Nit: 1, Pre-existing: 0
No blocking issues

I couldn't run anything. Bash was denied in this session and no werkzeug install turned up in the repo, so I didn't run the new tests or mypy. Everything below comes from reading the code.

**What I checked and found sound**

- **`src/flask/app.py:725-727`:** `urlsplit(f"//{server_name}")` with `.hostname` / `.port` handles `[::1]:8080` correctly (host `::1`, port `8080`). It behaves the same as the old `partition` code on the other inputs I traced:
  - `localhost:8080` and `localhost:0` give the same host and port as before. `sn_port is not None` at line 737 keeps port 0 working, and the existing parametrize case `(None, None, "localhost:0", "localhost", 0)` covers it.
  - A trailing colon (`example.com:`) gives `.port` → `None`, so the port falls back to 5000, as before.
  - A non-numeric port raises `ValueError`, as `int(sn_port)` did before.
  - `.hostname` lowercases the host, which is harmless for binding.
- **`src/flask/app.py:751`:** dropping `t.cast(str, host)` is justified. `host` is narrowed to `str` by the `if not host:` block at lines 729-733, and `sn_host` is only used after the `if sn_host:` truthiness check.
- **`src/flask/testing.py:180`:** `urlsplit(ctx.request.host_url).hostname or "localhost"` reuses the `urlsplit` import already at `testing.py:9`. It turns `[::1]:8000` into `::1`, which is the hostname-based domain that werkzeug's cookie matching would look up. The new test `test_session_transaction_ipv6` exercises the full round trip: it sets a value in `session_transaction` and reads it back in a later `get`.
- **Tests:** both changes come with a test in the style of their neighbours: a new parametrize row in `tests/test_basic.py:1913`, and a sibling of `test_session_transactions` in `tests/test_testing.py`.
- **Changelog:** there's no CHANGES.rst entry. That's fine: `docs/pallets/.github/CONTRIBUTING.md:102` says "Adding a changelog entry is optional, a maintainer will write one".
- **AI policy:** `pallets/.github/CONTRIBUTING.md:22` says "AI-generated PRs and issues are closed on sight." Nothing in this diff or body shows AI generation: no attribution line, no stray scripts, and the change is a focused two-site fix. So I have no finding here.

**Nits**

- **`pr-body.md:1-19`:** The PR template's HTML comment checklist (`<!-- Ensure each step in CONTRIBUTING.rst is complete ... -->`) is still in the body. The title also has an unbalanced backtick: `` `.partition(":") usage``. Delete the comment and close the backtick (`` `.partition(":")` ``). The body could also say which two sites changed (`Flask.run` with SERVER_NAME, and `FlaskClient.session_transaction`) so the reviewer doesn't have to work that out from the diff. Basis: read

Would merge.
