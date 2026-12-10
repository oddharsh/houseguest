I'd merge this once a CHANGES.rst entry is added.

Important: 0, Nit: 2, Pre-existing: 0
No blocking issues

I couldn't run the tests: shell access was denied in this session, and there's no installed werkzeug in the clone to check against. Everything below comes from reading the code.

**What I checked**

- **`app.run()` (`src/flask/app.py:724-740`).** Parsing `SERVER_NAME` with `urlsplit(f"//{server_name}")` behaves the same as the old `partition(":")` for every existing input:
  - `"localhost:0"` still gives port 0, because the check is now `is not None` instead of truthiness on a string.
  - `"localhost:"` still falls back to 5000.
  - `"host:abc"` still raises `ValueError`, as the old `int()` call did.
  - The only differences: the host is now lowercased, which doesn't matter for binding, and a port above 65535 now fails earlier, in `urlsplit` instead of at bind. Neither breaks a real input.
  - Dropping `t.cast(str, host)` at `:751` is fine. `host` is narrowed to `str` by the `if not host:` block above it.
- **`session_transaction` (`src/flask/testing.py:180`).** `urlsplit(ctx.request.host_url).hostname or "localhost"` is the right fix. For `[::1]:8000`, the old `request.host.partition(":")[0]` returned `"["`. As I recall werkzeug's `Client.open` / `_add_cookies_to_wsgi`, they derive the server name the same way (`urlsplit(...).hostname or "localhost"`). That makes the lowercasing here consistent with werkzeug rather than a new mismatch, but it's from memory and not checked against the source. `urlsplit` was already imported in this file (`:9`).
- **Tests.** Both new tests fail without the change:
  - The parametrized `"[::1]:8080"` case in `tests/test_basic.py:1913` would have passed `"[::1]"` as the host.
  - In `test_session_transaction_ipv6`, the cookie would have been stored for domain `"["`, so the follow-up `GET` would return `"None"`, not `"42"`.
  - Neither test asserts more than the contract promises.
- **AI policy** (`pallets/.github/CONTRIBUTING.md:22`: "AI-generated PRs and issues are closed on sight…"). Nothing in the diff or the body reads as machine-written. The body is three short lines plus the template comment, and the change is minimal. No finding.

**Nits**

1. **No changelog entry.** `.github/pull_request_template.md`, which the body still carries at `pr-body.md:13`, says: "Add an entry in CHANGES.rst summarizing the change and linking to the issue." `app.run()` with an IPv6 `SERVER_NAME` is a user-visible bug fix, so it needs a line under 3.2.0 (or the next patch release) with `` :issue:`6093` ``.
2. **Broken backticks in the title.** `pr-body.md:1` reads ``Fix `.partition(":") usage on potential IPv6 addresses``. The second backtick is missing, so it renders badly. It should be ``Fix `.partition(":")` usage…``.

**Lean**

Nothing to cut. The diff adds roughly as many lines as it removes, uses the standard library's `urlsplit` instead of hand-parsing the brackets, and adds no new abstraction.
