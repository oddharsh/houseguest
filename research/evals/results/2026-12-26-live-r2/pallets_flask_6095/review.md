Important: 0, Nit: 1, Pre-existing: 0
No blocking issues

I'd merge this. All checks below came from reading the code. Bash was denied in this session, so I couldn't run the test suite under the old or new pytest.

**What I checked**

- **Private pytest API is fully gone.** No `_pytest` imports, `monkeypatch._setitem` or `notset` remain under `tests/` or `src/`. That was the whole ask of #6071.
- **The five standard variables are still cleared for every test.** Before, they were reset after each test. Now `tests/conftest.py:11-24` deletes them at the start of each test, so every test still starts without `FLASK_DEBUG` or the other four. The code that sets them without monkeypatch (`src/flask/cli.py:481` and `src/flask/cli.py:675`) can still leak a value out of one test, but the next test deletes it before running.
- **The leak the body admits to is real, and harmless here.** `monkeypatch.delenv(key, False)` records nothing when the key is absent. So in `test_load_dotenv` and `test_dotenv_path` (`tests/test_cli.py:536-537` and `:559-560`), whatever `load_dotenv` writes stays in the environment after the test: FOO, BAR, SPAM and HAM in the first, FOO, BAR and EGGS in the second. The old code undid these unconditionally. But the only tests that read FOO are the two the PR updates to delete it first (`tests/test_cli.py:568` and `:577`). No other test reads BAR, SPAM, HAM or EGGS. `tests/test_apps/.env` and `.flaskenv` set no `FLASK_*` keys, so `from_prefixed_env` tests can't pick anything up. The body names this tradeoff and gives its reason.
- **The body's claim about `test_disable_dotenv_from_env` holds.** At base, no fixture removed `FOO`, so running that test alone with `FOO` set in the shell fails the assert at `tests/test_cli.py:581`. The new `delenv` at `:577` fixes that.
- **AI policy.** `pallets/.github/CONTRIBUTING.md:22` closes AI-generated PRs on sight. Nothing in the diff or body points to AI authorship: the body is specific, first-hand and names its own tradeoff. So there's no finding here.
- **Changelog.** Not needed; the change touches tests only.

**Nit**

- `tests/conftest.py:24`: the bare `yield` at the end of `_standard_os_environ` does nothing. The fixture has no teardown of its own, and the `monkeypatch` fixture already undoes its changes. Dropping the line leaves an ordinary setup-only autouse fixture. Basis: read

Lean: -1 lines possible
