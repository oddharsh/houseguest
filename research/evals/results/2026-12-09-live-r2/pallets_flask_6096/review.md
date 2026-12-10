Important: 0, Nit: 2, Pre-existing: 0
No blocking issues

I checked the change against the repo and found nothing that needs fixing first. Both old `.partition(":")` calls are now gone from `src/`, so none were missed. Both new tests would fail without the fix:
- **`test_run_from_config` with `[::1]:8080`:** before the fix, the host came out as `"["` and the port as `":1]:8080"`, so `int()` raised `ValueError`.
- **`test_session_transaction_ipv6`:** before the fix, the cookie was stored under domain `"["`. The follow-up `client.get` to `[::1]` therefore sent no session, and the response was `"None"`, not `"42"`.

Edge cases I traced through:
- **Port 0:** changing `elif sn_port:` to `elif sn_port is not None:` (`src/flask/app.py:737`) is needed because `.port` now returns an int, and the int `0` counts as false. The existing `"localhost:0"` case still passes.
- **Missing port:** `"localhost:"` and `"[::1]"` still fall back to port 5000.
- **Bad port:** `"localhost:abc"` still raises `ValueError`, as it did before.
- **Removed `t.cast`:** `host` is still always a `str` by the time `run_simple` is called (line 751), because both branches assign a string.

The PR does not add an entry to `CHANGES.rst`. That isn't a finding: the org's `CONTRIBUTING.md` says "Adding a changelog entry is optional, a maintainer will write one if you're not sure how to," and that outweighs the PR template.

**AI policy:** the org's `CONTRIBUTING.md` says "AI-generated PRs and issues are closed on sight." Nothing in this diff or body reads as machine-written. The body is three terse lines with the template comment left in, and the title has a typo. I found no sign of AI generation to report.

### Nits

1. **The PR targets the wrong branch for a bug fix.** The org's `CONTRIBUTING.md` (lines 30 and 108) says: "The 'stable' branch is the target for bug and documentation fixes, otherwise the target is 'main'." This base is `main`: `CHANGES.rst:1` opens with `Version 3.2.0 / Unreleased`, and the merged `RequestContext`/`AppContext` work is on it. Since this fixes a bug (#6093), it should go to `stable`, unless the maintainers decide IPv6 `SERVER_NAME` support is new 3.2 behavior. Maintainers usually retarget this themselves.

2. **The title and body are thin.**
   - The title's backticks are unbalanced: `` Fix `.partition(":") usage `` has no closing backtick, so it renders badly.
   - "Replace them with alternatives" doesn't say what the alternatives are. One sentence would do it: "Use `urlsplit(...).hostname/.port`, which strips IPv6 brackets, in `Flask.run` and `FlaskClient.session_transaction`."
   - The template's HTML comment is still in the body.

Would merge after retargeting to `stable` (or a maintainer confirming `main`).
