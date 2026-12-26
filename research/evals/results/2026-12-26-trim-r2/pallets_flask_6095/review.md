I'd merge this on the code alone. One question needs an answer first: Pallets' org-wide rule closes AI-generated PRs on sight.

Important: 1, Nit: 2, Pre-existing: 0

### Important

**Contribution policy**

1. **AI-generated PRs are closed without review.** `pallets/.github/CONTRIBUTING.md:22` says: "AI-generated PRs and issues are closed on sight, without review or discussion. This applies regardless of code quality or correctness." Flask has no CONTRIBUTING of its own, so this org default applies, and palletsprojects.com/contributing also points to the LLM and AI Policy. Maintainers enforce it: ThiefMaster closed #6047–#6051 as "AI slop", and davidism closed #6025 and #6018 as "LLM junk". The body says nothing about how the change was written. If any AI tool wrote or drafted this diff or body, it gets closed whatever its quality, and fixing it won't help. The only fix is for a human to write it from scratch.
   Holds if: the PR's code or text was AI-generated or AI-drafted.

### Nits

1. **Dotenv variables now carry over to later tests** (`tests/test_cli.py:536-537`, `:559-560`).
   - pytest's `monkeypatch.delenv(key, False)` records nothing when the key is absent. The comment the PR removed ("can't use monkeypatch.delitem since the keys don't exist yet") was warning about exactly this.
   - The old code queued these keys to be deleted on teardown. The new code doesn't, so after `test_load_dotenv` calls `load_dotenv()`, `FOO=env`, `BAR=bar`, `SPAM=1` and `HAM=火腿` stay in `os.environ` for the rest of the session. `test_dotenv_path` also leaves `EGGS=0` behind (from `.flaskenv`).
   - The PR has to add `delenv("FOO")` to `test_dotenv_optional` and `test_disable_dotenv_from_env` to cope. That's a sign every future test reading these names has to remember to do the same.
   - The body admits the leak and argues it's fine. Nothing in the repo breaks today: no other test reads these names, and `test_config` swaps out `os.environ` completely. Still, restoring the whole environment once in the autouse fixture would keep the old isolation with public API only. For example, snapshot `dict(os.environ)` before the `yield`, then `clear()` and `update()` from it afterwards.
2. **Unneeded `yield`** (`tests/conftest.py:24`). The fixture has no teardown, so the bare `yield` and the blank line before it can go; `monkeypatch` undoes its own changes.

### Checks on the body

- **Fixture behaviour:** the new function-scoped autouse fixture clears the same five `FLASK_*`/`WERKZEUG_*` keys before every test. If a test sets one directly (the CLI sets `FLASK_RUN_FROM_CLI`/`FLASK_DEBUG`), the next test's fixture clears it again. That matches the old behaviour for these keys.
- **Removed fixture:** nothing else in `tests/` referred to `_reset_os_environ`.
- **Private API:** no `_pytest`, `notset` or `_setitem` use is left.
- **Not checked:** the pytest 9.1 incompatibility the PR fixes. I couldn't confirm it offline.

Lean: -2 lines possible
