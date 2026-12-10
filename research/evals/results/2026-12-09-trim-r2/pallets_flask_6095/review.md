I've finished going through the diff, the test files and the dotenv fixtures. I'm writing up the review now.

Important: 0, Nit: 2, Pre-existing: 0
No blocking issues

I couldn't use the shell in this session, so I didn't run the test suite. I also didn't check the claim that pytest 9.1 drops `MonkeyPatch._setitem`, because that would need the network. All of the following comes from reading the code.

**Does the body's claim hold?** Yes. In the old code, `test_load_dotenv` added `(os.environ, "FOO", notset)` to the monkeypatch's private undo list. Undoing it deleted `FOO` even when the user had `FOO` set in their shell. So `test_disable_dotenv_from_env` (`tests/test_cli.py:575-581`) and `test_dotenv_optional` only passed when that earlier test had already run. The two new `monkeypatch.delenv("FOO", False)` lines fix that.

**The five standard variables.** The new function-scoped fixture deletes `FLASK_ENV_FILE`, `FLASK_APP`, `FLASK_DEBUG`, `FLASK_RUN_FROM_CLI` and `WERKZEUG_RUN_MAIN` at the start of every test. `FlaskGroup` writes `FLASK_RUN_FROM_CLI` and `FLASK_DEBUG` directly into `os.environ`, but the next test's setup clears them again, so no test sees a stale value.

### Nits

1. **`tests/test_cli.py:536-537` and `559-560`: variables loaded from the dotenv files now stay set for the rest of the run.** If a variable is absent, `monkeypatch.delenv(name, raising=False)` doesn't record anything to undo.
   - After `test_load_dotenv`, `FOO=env`, `BAR=bar`, `SPAM=1` and `HAM=火腿` stay in `os.environ`. `test_dotenv_path` leaves `EGGS=0` behind.
   - Before this PR, all of these were removed after the test. The deleted `_reset_os_environ` docstring stated that as the purpose: reset the environment "after each test, in case a test changed something without cleaning up."
   - Nothing breaks today, since the two tests that check for `FOO` now delete it themselves, and the body admits the leak.
   - A snapshot fixture would keep that guarantee using only public API, so neither test would need the new `delenv` lines:
     ```python
     saved = os.environ.copy(); yield; os.environ.clear(); os.environ.update(saved)
     ```
     It could also live in `test_load_dotenv` and `test_dotenv_path`.
2. **AI policy.** The org's `pallets/.github/CONTRIBUTING.md:22` says: "AI-generated PRs and issues are closed on sight, without review or discussion." Maintainers have recently closed several PRs on these grounds (#6047–#6051, #6018, #6025). Nothing in this diff or body suggests it was AI-generated: it's small, specific and explains its reasoning. If an AI tool did write it, though, that rule closes it regardless of the code. The author should be ready to stand behind it as their own work.

### Lean
- **`tests/conftest.py:24`:** the bare `yield` at the end of `_standard_os_environ` does nothing because there's no teardown after it. A plain fixture function behaves the same; the monkeypatch fixture already handles undo.

Lean: -1 lines possible

I would merge this. The code is correct, it removes the dependency on pytest's private API, and it fixes a real dependency on test order. I'd suggest the snapshot fixture but wouldn't require it.
