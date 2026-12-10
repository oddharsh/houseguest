Important: 1, Nit: 2, Pre-existing: 0

**Important**

1. **No CHANGES.rst entry.** The PR template (`.github/pull_request_template.md:23`) says: "Add an entry in CHANGES.rst summarizing the change and linking to the issue." The diff doesn't touch `CHANGES.rst`, and the "Unreleased" 3.2.0 section has nothing about #6093. The user-visible change needs a line there. Two things changed:
   - `app.run()` now accepts an IPv6 `SERVER_NAME` such as `[::1]:8080`. Before, it crashed on `int(":1]:8080")`.
   - `session_transaction` now stores cookies under the right host for an IPv6 `base_url`. Before, it used the domain `"["`.

   The PR also leaves the template's checklist comment in the body unchanged, which shows the checklist was seen but not acted on.

**Nit**

1. **The PR body is vague and badly formatted.**
   - The title has an unclosed backtick: `` Fix `.partition(":") usage ``.
   - "Replace them with alternatives" doesn't say what replaced them or what changes for users. It could say the two sites now use `urlsplit(...).hostname`/`.port`, matching how `testing.py:75` already parses URLs, and state the before/after for each site.
   - The template comment is still in the body.
2. **Hostname is lowercased and `SERVER_NAME` ports are now checked against the 0–65535 range.** `src/flask/app.py:725-727` now uses `urlsplit(...).hostname`, which lowercases the host: `SERVER_NAME="MyHost:8080"` now passes `"myhost"` to `run_simple`. And `.port` raises `ValueError: Port out of range` for `localhost:99999` inside `app.run()`, where before the value went through to `run_simple`. Neither change is harmful: hostnames are case-insensitive, and the old code failed later at bind anyway. The body just doesn't mention either one.

**Checked and fine**
- **Both tests catch a regression.** With the old `partition`, the `[::1]:8080` row in `tests/test_basic.py:1913` raises `ValueError` from `int(":1]:8080")`. `test_session_transaction_ipv6` gets `"None"`, because the cookie went under domain `"["`.
- **The port-0 case still works.** Changing `elif sn_port` to `elif sn_port is not None` keeps the existing `localhost:0` → `0` test row passing, now that `sn_port` is an int rather than a string.
- **Dropping `t.cast(str, host)` in `app.py:751` is safe.** Both branches of `if not host:` assign a `str`, so the cast is no longer needed.
- **`urlsplit(...).hostname or "localhost"` in `testing.py:180` matches Werkzeug.** I'm going from memory here, since I couldn't open Werkzeug's source in this environment: its `Client` cookie code uses the same fallback.

I'd merge this once the changelog entry is added and the body is fixed. The code change is small and correct, and the tests cover both sites.
