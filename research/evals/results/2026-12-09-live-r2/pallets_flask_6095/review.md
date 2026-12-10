Important: 0, Nit: 2, Pre-existing: 0
No blocking issues

I'd merge this. It drops the last two uses of private pytest API: the `from _pytest import monkeypatch` / `notset` imports and the `monkeypatch._setitem` writes. Nothing else in the repo still imports from `_pytest`. The body is honest that the environment can now be left "dirty", and its claim about `test_disable_dotenv_from_env` checks out. That test asserts `"FOO" not in os.environ` (`tests/test_cli.py:581`), so on the base, running it alone with `FOO` exported would fail.

**Policy:** `pallets/.github/CONTRIBUTING.md` says "AI-generated PRs and issues are closed on sight, without review or discussion." Nothing in the body or diff reads as machine-written: it has a human typo ("lead to"), two spaces after periods, and a narrow, specific claim. So this isn't a finding. Per the same file, no changelog entry is needed: "Don't add an entry for changes that only affect documentation or project internals."

**Nit: the dotenv tests now leave real values in `os.environ` for the rest of the session, and the old code deliberately prevented that.**
- `flask.cli.load_dotenv` writes straight to `os.environ` (`src/flask/cli.py:769`).
- `monkeypatch.delenv(key, False)` on a key that doesn't exist records nothing to undo. The removed comment at `tests/test_cli.py:537` ("can't use monkeypatch.delitem since the keys don't exist yet") was there for exactly this reason.
- So after `test_load_dotenv` (`tests/test_cli.py:535`), `FOO=env`, `BAR=bar`, `SPAM=1` and `HAM=火腿` stay set. After `test_dotenv_path` (`:558`), `FOO`, `BAR` and `EGGS=0` stay set.

Nothing fails today, because the two tests that read `FOO` now clear it themselves, and the body accepts this tradeoff. If maintainers want the old cleanup back using public API only, either of these works:
- At the top of those two tests: `monkeypatch.setattr(os, "environ", os.environ.copy())`. This works because both `load_dotenv` and the assertions look up `os.environ` when they run.
- Or call `monkeypatch.setenv(item, "x")` before each `delenv`, so undo deletes the key again.

**Nit: the conftest fixture has a leftover `yield` and an out-of-date docstring (`tests/conftest.py:12-13`, `:24`).**
- The fixture has no teardown, so the bare `yield` does nothing. A plain function body behaves the same, and monkeypatch still undoes everything.
- The docstring says the fixture sets "standard values", but it only deletes five keys. "Remove Flask/Werkzeug env vars that change CLI behavior" would be accurate.

Lean: -2 lines possible (drop `yield` and the blank line before it in `tests/conftest.py`).
