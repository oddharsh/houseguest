Important: 0, Nit: 2, Pre-existing: 0
No blocking issues

This is a small change to the tests only. It replaces the private `monkeypatch._setitem` and `_pytest.monkeypatch.notset` calls with the public `monkeypatch.delenv(key, False)`. I'd merge it.

**What I checked**
- **The body's example holds.** On base, the session fixture cleared only the five `FLASK_*`/`WERKZEUG_*` keys and never `FOO`. So running `test_disable_dotenv_from_env` (or `test_dotenv_optional`) alone with `FOO` set in the shell fails on `assert "FOO" not in os.environ`. The new `monkeypatch.delenv("FOO", False)` at `tests/test_cli.py:568` and `:577` fixes that.
- **No setup is lost by moving the fixture from session to function scope.** `tests/` has no other session- or module-scoped fixtures, so nothing ran under the old session-wide clean environment that now misses it.
- **The five standard keys are still cleared before every test,** so a test that leaks one of them can't affect the next test.
- **AI policy.** The Pallets org `CONTRIBUTING.md` closes AI-generated PRs on sight. Nothing in the body or diff points to generation; the body is specific and its claims are correct. There's no ledger for this PR, so this is my reading, not a confirmed finding.

**Nits**

1. **The dotenv tests now leave variables set in `os.environ` for the rest of the session** (`tests/test_cli.py:536-537`, `:559-560`). `delenv(key, False)` records nothing to undo when the key is absent, so whatever `load_dotenv()` then sets stays:
   - `test_load_dotenv` leaves `FOO=env`, `BAR=bar`, `SPAM=1` and `HAM=火腿`.
   - `test_dotenv_path` then leaves `EGGS=0`.

   Base's `_setitem.append((os.environ, item, notset))` deleted these after the test. The body admits this and argues other tests must clean up anyway, and no test in the repo reads these keys without clearing them first. So it isn't a bug today. It does drop the old "reset after each test" guarantee. One public-API way to keep it is to wrap the test body in `with mock.patch.dict(os.environ):`; a maintainer may prefer that to the trade-off.

2. **`tests/conftest.py:23`: the bare `yield`** (and the blank line before it) does nothing because there's no teardown after it. A plain fixture with no `yield` behaves the same, since `monkeypatch` handles the undo.

Lean: -2 lines possible
