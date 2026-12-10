Important: 1, Nit: 0, Pre-existing: 0

The fix itself is right, and I'd merge it once there's a changelog entry.

**Important**

1. **No `CHANGES.rst` entry.** The PR template (`.github/pull_request_template.md`) is quoted in the drafted body and asks the contributor to: "Add an entry in CHANGES.rst summarizing the change and linking to the issue." The diff doesn't touch `CHANGES.rst`, and the 3.2.0 section has nothing for #6093. Both fixes change behavior users can see:
   - `app.run()` with `SERVER_NAME="[::1]:8080"` used to raise `ValueError` from `int(":1]:8080")`. It now binds `::1:8080`.
   - `session_transaction()` against an IPv6 `base_url` used to store the cookie under domain `"["`, so the next request never sent it.

   Fix: add one bullet under Version 3.2.0 that links `:issue:\`6093\``.

**What I checked and found fine**

- **Both tests fail without the change.**
  - `tests/test_basic.py:1913`: the old code's `partition(":")` gave host `"["` and port `":1]:8080"`, so `int()` raised.
  - `tests/test_testing.py:174`: the old cookie domain `"["` doesn't match `::1`, so the second request would get `"None"`, not `"42"`.
- **The new SERVER_NAME parsing matches the old behavior on other inputs.**
  - `"localhost:"`: `urlsplit` gives `.port` of `None`, so the port falls back to 5000, same as the old falsy `""`.
  - `"host:abc"`: `.port` still raises `ValueError`.
  - `"host:0"`: the `is not None` check keeps port 0, which the existing `"localhost:0"` case covers.
- **`testing.py:180` follows its peer.** `urlsplit(...).hostname or "localhost"` is the same way werkzeug's `Client` gets the server name it passes to `_update_cookies_from_response`. `urlsplit` was already imported in that module (line 9).
- **The PR covers every instance of the bug.** No other `partition(":")` or `split(":")` on a host is left in `src/`.
- **Dropping `t.cast` at `app.py:751` is safe.** `host` is narrowed to `str` by the `if not host:` branches above it.
- **Nothing triggers the pallets AI policy.** The policy is "AI-generated PRs and issues are closed on sight" (`pallets/.github/CONTRIBUTING.md:23`). The body is short and specific, and nothing in the diff or text reads as machine-written. The one oddity is an unclosed backtick in the title, which looks like a human typo.
