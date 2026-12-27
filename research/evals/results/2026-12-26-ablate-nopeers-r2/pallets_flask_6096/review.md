Important: 0, Nit: 0, Pre-existing: 0
No blocking issues

I'd merge this. I checked these points against the code:

- **Coverage.** The two `partition(":")` calls the diff replaces were the only ones in `src/`. A search for `partition(":")`, `split(":"` and `rsplit(":"` finds nothing else, so the PR fixes every place the bug occurs.
- **`app.run` (`src/flask/app.py:724-740`).** `urlsplit(f"//{server_name}")` behaves the same as the old code on every input the existing tests cover:
  - `"localhost:0"` still gives port 0, because `is not None` keeps 0, just as the truthy string `"0"` did before.
  - A trailing `"localhost:"` still falls back to 5000.
  - A non-numeric port still raises `ValueError`.
  - `"[::1]:8080"` now gives `("::1", 8080)`, and the new test row at `tests/test_basic.py:1913` covers that case.

  Two behaviors are new but harmless for binding: `.hostname` lowercases the host, and an out-of-range port now raises `ValueError` here instead of failing later in `run_simple`.
- **Removing `t.cast(str, host)` (`app.py:751`).** Both branches of `if not host:` leave `host` as a `str`, so the cast had nothing left to do. I couldn't run mypy or pyright to confirm.
- **`session_transaction` (`src/flask/testing.py:180`).** `urlsplit(ctx.request.host_url).hostname or "localhost"` returns the same bare, lowercased host for both `[::1]` and ordinary hosts. `urlsplit` was already imported at `testing.py:9`. The new test `test_session_transaction_ipv6` does a round trip through `client.get` with the same base URL, so it would fail if the host key didn't match what Werkzeug's client stores. I couldn't open Werkzeug's source here, so whether the key format matches its own handling rests on that test passing.
- **Changelog.** There's no CHANGES.rst entry. `pallets/.github/CONTRIBUTING.md:102` says "Adding a changelog entry is optional, a maintainer will write one," so this doesn't hold the merge.
- **AI policy.** `pallets/.github/CONTRIBUTING.md:22` closes AI-generated PRs on sight. The terse body and the small, focused diff give no sign of that, so I'm not raising it.

I couldn't run anything: the shell was denied, so pytest and mypy didn't run and every conclusion above comes from reading the code.
