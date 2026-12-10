Important: 0, Nit: 1, Pre-existing: 0
No blocking issues

This is a tests-only change. It swaps pytest's private monkeypatch internals (`_setitem` and `notset`) for the public `monkeypatch.delenv`. I checked it against `tests/conftest.py`, the dotenv tests in `tests/test_cli.py:534-581`, and the fixture files `tests/test_apps/.env` and `.flaskenv`.

**Does the change do what the body says?**
- **Env vars that Flask itself sets:** These are `FLASK_APP`, `FLASK_DEBUG`, `FLASK_RUN_FROM_CLI`, `WERKZEUG_RUN_MAIN` and `FLASK_ENV_FILE`. The new autouse fixture removes them before every test. Anything a test sets is removed again before the next test starts. Values from the user's own shell are put back after each test, because `delenv` records a key that exists. So the isolation the old session fixture plus `_reset_os_environ` gave is kept, just at the start of each test instead of at teardown.
- **The ordering bug named in the body:** `test_disable_dotenv_from_env` asserts `"FOO" not in os.environ` at `tests/test_cli.py:581`. Before this PR, it only passed if an earlier test had removed `FOO`. The new `delenv("FOO", False)` at line 577 fixes that, and line 568 does the same for `test_dotenv_optional`.
- **Changelog:** The PR template asks for a `CHANGES.rst` entry, but that's for user-facing changes, and test plumbing doesn't need one.

**Nit**
- **Dotenv variables now leak for the rest of the session** (`tests/test_cli.py:536-537` and `559-560`). The old code queued `(os.environ, key, notset)`, so at teardown those keys were deleted even if `load_dotenv` had created them. `monkeypatch.delenv(key, False)` on a key that doesn't exist records nothing. So once `test_load_dotenv` runs, `FOO=env`, `BAR=bar`, `SPAM=1` and `HAM=火腿` stay in `os.environ` for every later test in that process. No test asserts on these today, and the body admits the environment can be left "dirty." Still, any future test that assumes `FOO` is unset will depend on test order, which is the kind of bug this PR is fixing. A public-API fix: call `monkeypatch.setenv(item, "x")` and then `monkeypatch.delenv(item)`. Teardown then puts back "not set." Or each test could keep its own cleanup. I'd merge without this.

**Lean**
- The `yield` at `tests/conftest.py:24` does nothing, since there's no teardown after it, so the fixture can just return.

Lean: -1 lines possible

Policy context, not a finding about the code: `pallets/.github/CONTRIBUTING.md` says "AI-generated PRs and issues are closed on sight, without review or discussion." Nothing in this diff or body points to AI drafting, and there's no ledger. If it was drafted with AI, that policy decides the outcome no matter how good the code is.

On the code alone, I would merge.
