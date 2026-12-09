Important: 1, Nit: 1, Pre-existing: 0

### Important

**Leak: dotenv keys now outlive the tests that load them**

- `tests/test_cli.py:536-537` (`test_load_dotenv`) and `tests/test_cli.py:559-560` (`test_dotenv_path`)
- **What changed.** Before this PR, each key got a `(os.environ, item, notset)` entry, so monkeypatch's undo deleted it even if the test created it. The new `monkeypatch.delenv(item, False)` records nothing when the key is absent. pytest's `delitem` only appends to `_setitem` when `name in dic`.
- **The case.** On a normal machine, `FOO`, `BAR`, `SPAM` and `HAM` are unset when `test_load_dotenv` starts. `load_dotenv` then writes them straight into the environment (`src/flask/cli.py:769`, `os.environ[key] = value`), and nothing removes them at teardown. The same happens in `test_dotenv_path` with `FOO=flaskenv`, `BAR=bar` and `EGGS=0` from `tests/test_apps/.flaskenv`. All of them stay in `os.environ` for the rest of the session.
- **The PR already pays for the leak.** It had to add `monkeypatch.delenv("FOO", False)` to `test_dotenv_optional` (line 568) and `test_disable_dotenv_from_env` (line 577). Any future test that reads one of those keys will pass or fail depending on test order.
- **It ignores the comment it deletes.** The removed line at the old `test_cli.py:537` said "can't use monkeypatch.delitem since the keys don't exist yet". That is exactly this failure. The body says other tests have to clean up for user-set variables anyway. That covers values from the user's shell, which monkeypatch restores. It doesn't cover values the suite writes itself, which nothing restores now.
- **Fix with public API only.** Call `monkeypatch.setenv(item, "")` before `monkeypatch.delenv(item)`. `setenv` records the original state (unset), so undo deletes whatever `load_dotenv` wrote. This keeps the old cleanup guarantee without touching `_setitem`.

### Nit

- `tests/conftest.py:24`: the bare `yield` with no teardown after it does nothing. monkeypatch undoes its own changes at teardown, so the fixture can simply return.

### Not findings (checked)

- **The body's `FOO` claim holds.** With `FOO` set in the shell and the base's session fixture, `test_disable_dotenv_from_env` fails when run alone.
- **The 5 standard keys can now outlive a test.** cli code writes them directly (`cli.py:481` and `cli.py:675`). Every test's autouse fixture deletes them again before the test body runs, and no fixture in `tests/` has a broader scope (I grepped for `scope=`). So the leak can't reach a test.
- **No sign the PR is AI-generated.** The org's AI policy closes AI PRs on sight. The body reads hand-written (double spaces after periods, "lead" for "led"), and nothing in it matches that policy.

I'd merge after the one-line change to the two dotenv tests.

Lean: -2 lines possible

---

**Teaching note.** The lens here is docs as the oracle for intent. The deleted comment was the only written record of *why* the private API was used, and the new code reintroduces the case it warned about. The same shape shows up any time a "can't use X because Y" comment gets removed together with its workaround: check Y before trusting the replacement.

**To check yourself**

Background: monkeypatch keeps an undo log. Each `setenv`/`delenv` appends the key's prior value (or the `notset` marker), and teardown replays that log in reverse order. `delenv(k, raising=False)` on a missing key appends nothing.

Where to look: suppose you write `monkeypatch.setenv("FOO", "")` and then `monkeypatch.delenv("FOO")` at `test_cli.py:536`, and later `load_dotenv` sets `FOO=env`. Trace the 2 log entries through teardown.

What value does `FOO` have after teardown, and which log entry produces it?

Hint: replay the entries last-first, and ask what the first entry recorded when `FOO` didn't exist yet.
