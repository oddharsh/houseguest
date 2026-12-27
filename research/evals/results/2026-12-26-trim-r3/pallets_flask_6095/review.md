I'd merge this: nothing blocks it. It only touches the tests, and after the change no private pytest API is left in the repo (I searched for `_setitem`, `notset` and `_pytest`).

Important: 0, Nit: 2, Pre-existing: 0
No blocking issues

**What I checked**
- **Old vs new behaviour.** The old setup cleared five variables (`FLASK_ENV_FILE`, `FLASK_APP`, `FLASK_DEBUG`, `FLASK_RUN_FROM_CLI`, `WERKZEUG_RUN_MAIN`) once per session. It then pushed those entries into `monkeypatch._setitem`, so they were deleted again after every test. The new fixture deletes them before every test, so every test still starts without them. If a key is missing when the test starts, `delenv(key, False)` doesn't record anything, so a value a test writes stays set afterwards. That matters for two variables Flask sets directly:
  - `FLASK_DEBUG` at `src/flask/cli.py:481`
  - `FLASK_RUN_FROM_CLI` at `src/flask/cli.py:675`

  Either one stays set after the test, but the next test's fixture deletes it before that test runs. No session- or module-scoped fixture in `tests/conftest.py` reads the environment in the gap.
- **Dotenv tests.** `test_load_dotenv` now leaves `FOO`, `BAR`, `SPAM` and `HAM` set for the rest of the run. That's the cost of removing the private API, and the old comment at `tests/test_cli.py:537` ("keys don't exist yet") described exactly this. Only four tests read those keys: `test_load_dotenv`, `test_dotenv_path`, `test_dotenv_optional` and `test_disable_dotenv_from_env`. All four now clear them at the start. The body says this openly ("it is entirely possible for a test to leave the environment 'dirty'").
- **The body's claim about `test_disable_dotenv_from_env`** is correct. On the base commit nothing cleared `FOO` for that test, so it failed whenever `FOO` was already set in the environment.
- **The pytest 9.1 claim** I couldn't check: pytest isn't installed in this checkout, and the review is offline.

**Nits**
- `tests/conftest.py:24`: the bare `yield` isn't needed. The fixture does no teardown, and `monkeypatch` handles its own undo, so the fixture can just return.
- `tests/conftest.py:12`: the docstring still says "to have standard values". Since nothing is set and the fixture only deletes keys, "Unset Flask/Werkzeug environment variables before every test" would be more accurate.

**AI policy:** `pallets/.github/CONTRIBUTING.md:22` says "AI-generated PRs and issues are closed on sight, without review or discussion." Nothing in this diff or body points to AI generation, so I'm not raising it as a finding. If AI was used to write this PR, the policy applies regardless of what this review says.

Lean: -1 line possible
