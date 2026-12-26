Important: 0, Nit: 1, Pre-existing: 0
No blocking issues

I'd merge this once it has a changelog entry.

**What I checked**
- **Coverage.** The PR says it fixes two `.partition(":")` calls. Those are the only two in `src/`: no `partition(":")` or `split(":")` is left. No other code splits `SERVER_NAME` or the request host by hand.
- **`app.run` (`src/flask/app.py:724-740`).**
  - With `urlsplit(f"//{server_name}")`, `SERVER_NAME="[::1]:8080"` now gives host `::1` and port `8080`. Before, it gave host `[` and port `:1]:8080`, which crashed `int()`.
  - The edge cases behave as before:
    - `"localhost:"` gives port `None` and falls back to 5000, as the old `""` did.
    - `"localhost:0"` still gives 0, because the check is now `is not None`.
    - A non-numeric port still raises `ValueError`, from `.port` now rather than `int()`.
  - `hostname` lowercases the host, which makes no difference for binding.
  - Dropping `t.cast(str, host)` is safe. Both branches of `if not host:` leave `host` as a `str`, so type checkers narrow it without the cast.
- **`FlaskClient.session_transaction` (`src/flask/testing.py:180`).**
  - `urlsplit(ctx.request.host_url).hostname or "localhost"` takes the cookie domain from the parsed URL's `hostname`, with a `"localhost"` fallback. As far as I remember, Werkzeug's `Client` does the same when it stores cookies from a normal request. I couldn't confirm this here because Werkzeug isn't installed in the repo.
  - If that holds, cookies saved through `session_transaction` are stored under the same key as cookies from ordinary requests. That includes IPv6 hosts, which used to be stored under `[`.
- **Tests.** The new `test_run_from_config` case and `test_session_transaction_ipv6` each fail on the base code and pass with the change.

**Nit**
- **No changelog entry.** The diff doesn't touch `CHANGES.rst`. The PR template's checklist, which is still in the drafted body, asks for "an entry in CHANGES.rst summarizing the change and linking to the issue." Every entry under the unreleased 3.2.0 section links an issue or PR. Suggested entry: "`app.run` and `FlaskClient.session_transaction` handle IPv6 hosts in `SERVER_NAME` and `base_url`. :issue:`6093`".

**AI policy**
`pallets/.github/CONTRIBUTING.md` says "AI-generated PRs and issues are closed on sight." Nothing in the diff or body shows this PR is AI-generated, and there's no ledger to say otherwise, so I'm not raising it. If the contributor did use AI, that rule closes the PR whatever the code quality.
