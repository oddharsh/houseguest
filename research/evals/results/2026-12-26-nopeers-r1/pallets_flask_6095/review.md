Important: 1, Nit: 1, Pre-existing: 0

**Important**

**Test isolation: the dotenv tests now leave the keys they load set in `os.environ` for the rest of the session**

- `tests/test_cli.py:536-537` (`test_load_dotenv`). The base code had a comment, which the PR removes: "can't use monkeypatch.delitem since the keys don't exist yet". The PR then makes exactly that call as `monkeypatch.delenv(item, False)`. When a key is absent, which is the normal case on a clean machine, `delenv(..., raising=False)` records nothing to undo. Then `load_dotenv()` at :541 writes `FOO=env`, `BAR=bar`, `SPAM=1` and `HAM=火腿` straight into `os.environ` (see `tests/test_apps/.env:1-4` and `.flaskenv:2`). Nothing removes them afterwards. The base code avoided this by appending `(os.environ, item, notset)` to the undo list no matter what, so teardown deleted each key.
- `tests/test_cli.py:559-560` (`test_dotenv_path`). Same problem: `FOO=flaskenv`, `BAR=bar` and `EGGS=0` from `.flaskenv:1-3` stay set after the test.
- What this costs: every later test in the session runs with `FOO`, `BAR`, `SPAM`, `HAM` and `EGGS` set. That is the same order-dependent coupling the PR body blames for the `test_disable_dotenv_from_env` failure. The PR handles it by adding `delenv("FOO")` to the two tests it knows about (:568, :577), not by removing the leak.
- A public-API fix keeps the old guarantee: call `monkeypatch.setenv(item, "x")` and then `monkeypatch.delenv(item)`. Undo runs in reverse order, so it ends with the key deleted. This removes the private API use without bringing back the leak the deleted comment warned about. The body admits tests may now leave the environment "dirty", but these leaked values come from the test fixtures, not from the user, and a cleanup that works is available.
- Basis: argued. I read the test lines and env files quoted above. The claim that `delenv(name, raising=False)` records no undo entry for an absent key comes from my memory of `_pytest/monkeypatch.py`'s `delitem`. I couldn't open the installed pytest or run the suite because Bash was denied. Holds if: pytest's `MonkeyPatch.delitem` only appends to `_setitem` when `name in dic`.

**Nit**

- `tests/conftest.py:24`: the bare `yield` (and the blank line before it) does nothing in a fixture that has no teardown. Pytest undoes `monkeypatch` changes by itself, so the fixture can be a plain function. Basis: read.

Other things I checked that don't block:
- The diff only touches tests, so `.github/pull_request_template.md` doesn't call for a CHANGES entry.
- The claim in the body about `test_disable_dotenv_from_env` matches the code at `tests/test_cli.py:575-581`.
- `policy.md` quotes the org-wide AI policy: "AI-generated PRs and issues are closed on sight". Nothing in the diff or the body shows the PR is AI-generated, so I didn't raise it.

Lean: -2 lines possible
