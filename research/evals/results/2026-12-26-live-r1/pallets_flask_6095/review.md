Important: 0, Nit: 2, Pre-existing: 0
No blocking issues

I would merge this. It's a test-only change. It swaps the private `monkeypatch._setitem` / `_pytest.monkeypatch.notset` usage for the public `monkeypatch.delenv(key, False)`. Every test still starts with a clean environment: the autouse fixture at `tests/conftest.py:10-24` deletes `FLASK_ENV_FILE`, `FLASK_APP`, `FLASK_DEBUG`, `FLASK_RUN_FROM_CLI` and `WERKZEUG_RUN_MAIN` before each test. The source writes two of these straight to `os.environ` (`src/flask/cli.py:481` sets `FLASK_DEBUG`, `src/flask/cli.py:675` sets `FLASK_RUN_FROM_CLI`). Those values now persist between tests, but each test removes them again before it runs. No session- or module-scoped fixture reads them, so nothing sees them.

The body's own example holds up. `test_disable_dotenv_from_env` (`tests/test_cli.py:576-581`) asserts `"FOO" not in os.environ` and used to depend on test order; the new `monkeypatch.delenv("FOO", False)` on line 577 fixes that.

I can't see an AI-generated tell in the diff or the body, so the AI policy in `pallets/.github/CONTRIBUTING.md:22` gives me nothing concrete to raise.

### Nits

**1. The dotenv tests now leave their variables set for the rest of the session, and the public API could avoid that.**
- `tests/test_cli.py:536-537`: `test_load_dotenv` deletes `FOO`, `BAR`, `SPAM`, `HAM` with `delenv(item, False)`.
- `tests/test_cli.py:559-560`: `test_dotenv_path` does the same for `FOO`, `BAR`, `EGGS`.
- When a key is absent, `delenv(..., raising=False)` records nothing to undo.
- `load_dotenv` then writes `os.environ[key] = value` (`src/flask/cli.py:769`) from `tests/test_apps/.env` (`FOO=env`, `SPAM=1`, `EGGS=2`, `HAM=火腿`) and `.flaskenv` (`BAR=bar`, `EGGS=0`).
- So after these tests, `FOO`, `BAR`, `SPAM`, `HAM` and `EGGS` stay set. The old `_setitem.append((os.environ, item, notset))` deleted them at teardown.

Nothing breaks today. The only tests that read these keys are the four dotenv tests, which each clear what they assert on. `tests/test_config.py:145-162` replaces `os.environ` entirely. The body also states this trade-off openly.

The old cleanup can still be had through public calls: `monkeypatch.setenv(item, ""); monkeypatch.delenv(item)` records "unset" as the original value, so the variable is removed at teardown. I'd take the PR either way.

Basis: argued. The inferred step is pytest's `MonkeyPatch.delitem` behaviour, which I recalled rather than opened: it only records keys that are present. I couldn't open pytest's source or run the tests offline.

**2. `yield` at `tests/conftest.py:24` isn't needed.**
The fixture has no teardown of its own; the `monkeypatch` fixture undoes the deletions. Dropping the bare `yield` gives a plain setup fixture with the same behaviour. A function fixture with no `yield` is fine, and `app` and `client` in the same file already work that way.

Basis: read (`tests/conftest.py:10-24`, `tests/conftest.py:27-51`).

Lean: -1 line possible
