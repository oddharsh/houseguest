No contributor-added code breaks, but I'd hold the merge for one fix: the changelog entry is missing.

Important: 1, Nit: 1, Pre-existing: 0

## Important

**Missing changelog entry** (`CHANGES.rst`, nothing added)
- Flask's PR template (`.github/pull_request_template.md`, copied at the bottom of `pr-body.md`) says: "Add an entry in CHANGES.rst summarizing the change and linking to the issue."
- This PR changes what users see. `app.run()` with `SERVER_NAME="[::1]:8080"` used to crash: `int(":1]:8080")` raised a ValueError. It now listens on `::1` port 8080.
- `session_transaction` with an IPv6 `base_url` used to save the session cookie under the domain `"["`. Now it uses `"::1"`, so the cookie is sent back.
- But `CHANGES.rst` has nothing for it: no `:issue:`6093`` line in the Unreleased 3.2.0 section, or anywhere else.
- The fix is to add one bullet, such as "`run` and `session_transaction` handle IPv6 hosts. :issue:`6093`", in whichever section the maintainers want (3.2.0, or a 3.1.x bugfix section if this gets backported).

## Nit

**Title has an unclosed backtick** (`pr-body.md:1`): "Fix `.partition(":") usage…" is missing the closing backtick after `(":")`, so the title won't render as code.

## Checked and fine

- **`src/flask/app.py:725-738`**
  - `urlsplit(f"//{server_name}")` handles every existing row of `test_run_from_config`. For `localhost:0`, `.port` is `0`, and the new `is not None` check keeps port 0, as the old truthy check on the string `"0"` did.
  - An unparseable port still raises ValueError, just from `.port` now instead of `int()`.
  - The new `[::1]:8080` test row fails on the base, so it really tests the fix.
- **`run_simple(host, …)` without `t.cast`:** by that line `host` is always a `str`: either the `run()` argument or set in the `if not host` branch. So removing the cast is fine.
- **`src/flask/testing.py:180`**
  - `urlsplit(ctx.request.host_url).hostname or "localhost"` matches the form I remember Werkzeug's own client using when it attaches cookies to requests. If so, the domain saved here and the domain looked up later agree, and the new test covers that round trip.
  - I couldn't confirm this from code: there's no Werkzeug install in the checkout. I also had no shell, so I couldn't run the tests or mypy.
- `session_transaction` passes `base_url` through to `EnvironBuilder`, so the new test calls it correctly.
- **Contribution policy:** `policy.md` quotes Pallets' rule that AI-generated PRs are closed on sight. Nothing in this diff or body points to AI authorship, so I haven't raised it as a finding.

I'd merge once the changelog entry is added.
