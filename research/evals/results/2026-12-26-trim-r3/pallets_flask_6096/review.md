Important: 0, Nit: 2, Pre-existing: 0
No blocking issues

I checked both replacements against the old `partition(":")` behavior. Neither breaks a case that worked before.

**`app.run` (`src/flask/app.py:724-740`)**
- `"[::1]:8080"` used to give host `"["` and then crash on `int(":1]:8080")`. It now gives host `"::1"` and port `8080`. The new test case in `tests/test_basic.py` fails without the fix.
- `"localhost:"` still gives port 5000, because `.port` returns `None` and the new `is not None` check falls through to the default. `"localhost:0"` still gives port 0.
- A malformed port like `"host:abc"` raises `ValueError` before and after the change.
- Removing `t.cast(str, host)` is safe: mypy narrows `host` to `str` in both arms of `if not host`.
- One harmless difference: `.hostname` lowercases the host (`"MyHost:5000"` binds `myhost`), which doesn't change what address gets bound.

**`session_transaction` (`src/flask/testing.py:180`)**
- The cookie domain is now the bracket-free, lowercased hostname. Going from memory of Werkzeug's `Client.open` (I couldn't open its source offline), Werkzeug derives the cookie domain the same way, `urlsplit(...).hostname or "localhost"`. If so, the two paths now agree, and the `or "localhost"` fallback copies that peer rather than adding new code.
- The new `test_session_transaction_ipv6` checks the round trip: the cookie set inside the transaction is sent back on the next `client.get`.

I found no AI-generation evidence in the body or the diff, so the org-wide AI rule (`pallets/.github/CONTRIBUTING.md:22`) doesn't come into play.

### Nits

1. **Wrong target branch.** `pallets/.github/CONTRIBUTING.md:107-109` says: "The 'stable' branch is the target for bug and documentation fixes, otherwise the target is 'main'." This is a bug fix, but the base is `main`: the top of `CHANGES.rst` is the unreleased 3.2.0, which drops Python 3.9. The same `partition(":")` code is in 3.1.x. A maintainer can retarget it, so this doesn't block the merge.
2. **No changelog entry or `versionchanged`.** The PR template's checklist (`.github/pull_request_template.md:23-24`) asks for a `CHANGES.rst` entry and a `.. versionchanged::` note in `run`'s docstring, and the body leaves the template comment unfilled. CONTRIBUTING (`:102`) says changelog entries are optional and a maintainer will write one, so this is a nit. Separately, the title's opening backtick before `.partition` is never closed.

Would merge, after retargeting to `stable`.
