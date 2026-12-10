Important: 0, Nit: 2, Pre-existing: 0
No blocking issues

This is a tests-only change. It removes the use of pytest's private `monkeypatch._setitem` and `_pytest.monkeypatch.notset`, and replaces them with the public `monkeypatch.delenv(key, False)`. The body's claim about order dependence holds. On base, nothing removed `FOO` before `test_disable_dotenv_from_env` (`tests/test_cli.py:576`). So a user with `FOO` set in their shell would fail that test when running it alone, and the new `delenv("FOO", False)` calls at `:568` and `:577` fix that. Nothing in the body reads as machine-written. It explains a non-obvious trade-off in its own words, and nothing I could check offline marks it under the Pallets "closed on sight" AI rule in `pallets/.github/CONTRIBUTING.md`. I'd merge it.

**Nit: environment variables a test creates now stay set after it ends, and the PR deletes the comment explaining that.**
The old line at `tests/test_cli.py:537` said "can't use monkeypatch.delitem since the keys don't exist yet". The reason: when a key is missing, pytest's `delitem`/`delenv` with `raising=False` records nothing to undo. So after the change:
- `test_load_dotenv` (`tests/test_cli.py:535`) leaves `FOO=env`, `BAR=bar`, `SPAM=1`, `HAM=火腿` in `os.environ` for the rest of the session.
- `test_dotenv_path` (`:559`) leaves `FOO` and `BAR` the same way.
- `cli.py:481` (`FLASK_DEBUG`) and `cli.py:675` (`FLASK_RUN_FROM_CLI`) write to `os.environ` directly. On base those writes were wiped after every test; now each one lasts until the next test's autouse fixture deletes it.

I couldn't find a test that breaks from this. Every test that reads these variables now clears them first, and the body says openly that tests may leave the environment "dirty". So this isn't blocking. Two small things would help:
- The new docstring at `tests/conftest.py:12` could say that cleanup now happens only at the start of each test.
- If the old teardown behaviour matters to maintainers, `monkeypatch.setenv(item, "")` before `delenv` makes undo remove the key.

**Nit: the bare `yield` is unnecessary** (`tests/conftest.py:24`).
The fixture has no teardown, and monkeypatch's own teardown does the undo. The blank line plus `yield` can go, and the fixture can simply return.

Lean: -2 lines possible
