I'd merge this. The only open point is the AI policy, which I couldn't settle from the code.

Important: 0, Nit: 2, Pre-existing: 0
No blocking issues

**What I checked**

- **`src/flask/app.py:724-740` (port 0 case).** `urlsplit(f"//{server_name}")` gives `[::1]:8080` → hostname `::1`, port `8080`. A plain `localhost:8080` still gives the same host and port as before. The switch from `elif sn_port:` to `elif sn_port is not None:` is needed. `.port` is now an `int`, so the old truthiness test would send `localhost:0` to 5000, and the existing parametrized case `(None, None, "localhost:0", "localhost", 0)` would fail.
- **Other `SERVER_NAME` inputs.**
  - `localhost:` (empty port) used to fall back to 5000, and `.port` is `None` here, so it still does.
  - `localhost:abc` used to raise `ValueError` from `int()`, and now raises `ValueError` from `.port`. Same failure.
  - `localhost:70000` now raises in `.port` instead of in `run_simple`.
- **`app.py:751`, dropping `t.cast(str, host)`.** The `if not host:` branch at `app.py:729-733` already narrows `host` to `str`, so the cast wasn't doing anything. I couldn't run mypy to confirm.
- **`src/flask/testing.py:180`.** `urlsplit` is already imported at `testing.py:9` and used at `:75`, so no new import is needed. `request.host_url` is always `scheme://host/`, so `.hostname` strips the brackets and port the way the new test needs.
- **Tests.** Both new tests target the two changed lines. On the base code, `test_run_from_config` with `[::1]:8080` gives host `"["` and `int("::1]:8080")`, and the session test stores the cookie under the domain `"["`. So both would fail without the change. I couldn't run them because Bash was denied here.

**Nits**

- **Nit: unfilled PR template.** The body ends with the commented-out template checklist (the HTML comment asking for an entry in CHANGES.rst), and no changelog entry was added. Under `pallets/.github/CONTRIBUTING.md:102`, "Adding a changelog entry is optional, a maintainer will write one if…", so this doesn't block. The title also has an unclosed backtick: "Fix `.partition(":") usage…". Basis: read
- **Nit: vague body.** "Replace them with alternatives" doesn't name what the code switches to. One line would help the reviewer: it now uses `urlsplit("//host").hostname`/`.port`, which strips IPv6 brackets and also lowercases the hostname. Basis: read

**AI policy (not a code finding)**

The org-wide `pallets/.github/CONTRIBUTING.md:22-23` says "AI-generated PRs and issues are closed on sight, without review or discussion." Nothing in this diff or body points to AI generation: it's a small, targeted fix with regression tests, and the template is left as-is. I'm not raising it as a finding. But if this PR was produced with an AI tool, that rule alone would get it closed, whatever the code quality.
