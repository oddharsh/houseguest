I've finished reading the diff and the tests around it. Writing up the review now.

Important: 0, Nit: 2, Pre-existing: 0
No blocking issues

This is a tests-only change that replaces pytest's private `monkeypatch._setitem` with the public `delenv`. Nothing in the diff reads as machine-written, so the org rule in `pallets/.github/CONTRIBUTING.md` ("AI-generated PRs and issues are closed on sight…") doesn't apply here. No changelog entry is needed either, because that file says "Don't add an entry for changes that only affect documentation or project internals." I would merge it.

**Nits**

1. **Some environment variables are no longer removed after the test that set them.** `tests/conftest.py:11-24`, `tests/test_cli.py:536-537`, `tests/test_cli.py:559-560`
   - **Why it happens:** pytest's `delitem` only records an undo entry when the key already exists. The old `notset` entries told monkeypatch to delete the key on teardown even if the test had created it. The new `delenv(key, False)` on a missing key records nothing.
   - **Concrete case:** `test_load_dotenv` calls `load_dotenv()`, which writes `os.environ[key] = value` directly (`src/flask/cli.py:769`). After the test, `FOO=env`, `BAR=bar`, `SPAM=1` and `HAM=火腿` stay set for the rest of the session. `test_dotenv_path` leaks `FOO` and `BAR` the same way. CLI tests leak `FLASK_DEBUG` (`cli.py:481`) and `FLASK_RUN_FROM_CLI` (`cli.py:675`) until the next test starts.
   - **Why it's only a nit:** the body says this is acceptable, and the two new `delenv("FOO", False)` lines at `test_cli.py:568,577` cover the current readers.
   - **Optional fix:** if you want teardown restored using only public API, use `monkeypatch.setenv(key, ""); monkeypatch.delenv(key)`. That records the original "unset" state, so undo removes whatever the test wrote. It costs one line per loop.

2. **The fixture has a `yield` with nothing after it.** `tests/conftest.py:24`
   - Nothing runs after `yield`, so it can be dropped and the fixture can be a plain function.
   - The docstring "to have standard values" is also a leftover from the old setenv-or-delenv logic. The fixture now only unsets variables, so "Unset Flask-related environment variables before every test" is more accurate.

Lean: -1 line possible
