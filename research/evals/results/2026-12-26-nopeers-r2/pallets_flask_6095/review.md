I've finished reading the diff, conftest, the dotenv tests and `load_dotenv`; here is the review.

Important: 0, Nit: 2, Pre-existing: 0
No blocking issues

The fix is sound. It drops `from _pytest import monkeypatch` and the `monkeypatch._setitem` pokes, which are what pytest 9.1 breaks, and uses only `monkeypatch.delenv`. The standard `FLASK_*`/`WERKZEUG_RUN_MAIN` keys are now deleted before each test instead of restored after it. That has the same effect on every test that follows. The flask code that writes these keys straight to `os.environ` (`src/flask/cli.py:481` `FLASK_DEBUG`, `cli.py:675` `FLASK_RUN_FROM_CLI`) is still covered. The two `delenv("FOO", False)` lines added to `test_dotenv_optional` and `test_disable_dotenv_from_env` fix a real dependence on test order: `FOO` comes from `tests/test_apps/.env`, and the body explains the case. I found no AI-generated signal to raise against the org policy, and test-only changes don't need a CHANGES entry.

**Nits**

1. **Dotenv tests now leave variables in `os.environ` for the rest of the session** (`tests/test_cli.py:536-537`, `tests/test_cli.py:559-560`)
   - Before, `monkeypatch._setitem.append((os.environ, item, notset))` recorded an undo even when the key didn't exist, so `FOO`/`BAR`/`SPAM`/`HAM`/`EGGS` were removed after the test.
   - Now `monkeypatch.delenv(item, False)` on a key that's absent records no undo. `load_dotenv` then writes those keys straight to the environment (`src/flask/cli.py:769` `os.environ[key] = value`), and nothing removes them.
   - Example: after `test_load_dotenv`, `FOO=env`, `BAR=bar`, `SPAM=1` and `HAM=火腿` stay set. After `test_dotenv_path`, `EGGS=0` and `BAR` stay set.
   - The body admits this, and no other test reads these keys (grep of `tests/`). So I'd merge as is.
   - If the maintainer wants the tests hermetic again with public API only, the usual idiom is `monkeypatch.setenv(item, ""); monkeypatch.delenv(item)`, which registers the restore.
   - Basis: read. The step about pytest's `delitem` skipping the undo record for a missing key comes from pytest's source as I remember it; I didn't open it here because pytest isn't vendored in the repo.

2. **`yield` with no teardown after it** (`tests/conftest.py:24`). The fixture does nothing after `yield`, so it can end after the loop, like a plain setup fixture. The bare `yield` and the blank line before it can go. Basis: read.

Would merge.

Lean: -2 lines possible
