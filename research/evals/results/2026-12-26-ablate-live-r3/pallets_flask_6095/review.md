Important: 0, Nit: 1, Pre-existing: 0
No blocking issues

This only changes tests. It removes every use of pytest's private API: after the PR, nothing in the repo matches `_pytest`, `_setitem` or `notset`. The PR template's CHANGES.rst item doesn't apply to a tests-only fix. I would merge it.

**What I checked**
- **Per-test reset still holds.** The old setup was a session fixture that deleted the five `FLASK_*`/`WERKZEUG_RUN_MAIN` keys, plus an autouse fixture that re-queued them for removal after each test. The new fixture deletes them at the start of every test (`tests/conftest.py:10-24`). So every test still starts without those keys, even if an earlier test set them through `os.environ` directly. The difference is only when the cleanup happens, and no test can see it.
- **The dotenv tests now leave variables behind.** `monkeypatch.delenv(name, False)` doesn't record a key that isn't set, which is the point of the removed comment "can't use monkeypatch.delitem since the keys don't exist yet". So `test_load_dotenv` (`tests/test_cli.py:535-552`) now leaves `FOO`, `BAR`, `SPAM` and `HAM` in `os.environ` for the rest of the session. The body says this openly. I looked for a test that this breaks and found none:
  - The only Python lines anywhere in the repo that use `BAR`/`SPAM`/`HAM`/`EGGS` are in `tests/test_cli.py:536-559`.
  - Every test that reads `FOO` now deletes it first (`tests/test_cli.py:559`, `:568`, `:577`).
  - The `FOO_SETTINGS` uses in `tests/test_config.py:149-171` read a different key, and `:155`/`:162` swap out `os.environ` entirely.
  
  Since nothing breaks and no written rule covers it, I'm not raising it.
- **The body's claim about `test_disable_dotenv_from_env`.** That test asserts `"FOO" not in os.environ` (`tests/test_cli.py:581`) and doesn't load dotenv itself. Before this PR, nothing in it cleared `FOO`, so the claim matches the code. The new `delenv("FOO", False)` at `:577` fixes it.
- **AI policy.** The org CONTRIBUTING says "AI-generated PRs and issues are closed on sight". Nothing in this diff or body points to AI authorship (there's no ledger, and the body reads as hand-written), so I have no finding here.

**Nit**
- `tests/conftest.py:24`: the trailing `yield` in `_standard_os_environ` does nothing. The fixture has no teardown, and monkeypatch's own teardown restores the keys either way. Removing the line changes nothing (lean ladder: dead code). Basis: read

Lean: -1 lines possible
