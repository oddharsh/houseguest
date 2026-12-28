I found no blocking issues. I would merge this after one small fix-up: adding a changelog entry. I couldn't run the tests or mypy here because shell access was denied, so everything below comes from reading the code.

Important: 0, Nit: 2, Pre-existing: 0
No blocking issues

**What I checked**

- **`run()` port parsing.** `src/flask/app.py:725-738` now uses `urlsplit(f"//{server_name}")`, so a `SERVER_NAME` of `[::1]:8080` gives host `::1` and port `8080`. The old `partition(":")` gave host `[` and then failed on `int(":1]:8080")`.
- **Edge cases match the old behaviour.**
  - `localhost:` gives port `None`, so the port still falls back to 5000.
  - A non-numeric port still raises `ValueError`, as `int()` did before.
  - An out-of-range port now raises `ValueError` up front instead of failing at socket bind, which is no worse.
  - `.hostname` lowercases the name, which doesn't matter for binding.
- **Removing `t.cast(str, host)` at `app.py:751`.** Both branches above it assign a `str` to `host` (`sn_host` when it is set, otherwise `"127.0.0.1"`), so mypy should still narrow `host` to `str`. I didn't run mypy.
- **Test client cookies.** `src/flask/testing.py:180`: `urlsplit` is already imported (`testing.py:9`). The old `"[::1]:8000".partition(":")[0]` gave `"["`, so the session cookie was saved for a domain that never matched later requests. The new test (`test_session_transaction_ipv6`) covers this and should fail without the fix.
- **No other uses left.** I searched `src/` for other `partition(":")` or `split(":")` calls on a host and found none; both instances in the linked issue are covered.
- **AI policy.** The pallets org `CONTRIBUTING.md` says AI-generated PRs are closed on sight. Nothing in this diff or body suggests that, so it's not a finding.

**Nits**

1. **No `CHANGES.rst` entry.** The PR template in the body asks for one: "Add an entry in CHANGES.rst summarizing the change and linking to the issue." The diff doesn't touch `CHANGES.rst`; its "Unreleased" 3.2.0 section (`CHANGES.rst:1-30`) is where a line with `:issue:\`6093\`` would go. Maintainers sometimes add this themselves, so it wouldn't hold the merge. Basis: read

2. **Unrelated cleanup at `src/flask/app.py:751`.** Dropping `t.cast(str, host)` isn't needed for the IPv6 fix. It looks type-correct, but keeping it would make the diff smaller and easier to review. Basis: argued (that mypy still passes is inferred from reading lines 729-733; I didn't run it)

Lean: -1 line possible
