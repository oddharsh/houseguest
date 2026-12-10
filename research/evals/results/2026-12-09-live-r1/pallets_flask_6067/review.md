Important: 3, Nit: 2, Pre-existing: 0

The change is a small extension hook, and nothing in the diff or body clearly reads as machine-written. The org's AI rule doesn't apply on this evidence. I'd still request changes: no discussion issue, no test, and the body's own example fails Flask's type checks.

## Important

**1. A new feature opened without an issue: the PR template's first step was skipped.**
`.github/pull_request_template.md` says: "Before opening a PR, open a ticket describing the issue or feature the PR will address. An issue is not required for fixing typos in documentation, or other simple non-code changes." This PR adds a public API: `Flask.is_json_response`, `src/flask/app.py:1271-1279`. The body links no issue and no prior discussion. Whether Flask wants a hook for this at all is the maintainers' call. Today, `make_response` treats only `dict` and `list` as JSON, by design: the 1.1 and 2.2 `versionchanged` notes at `app.py:1174-1179` show each type was added deliberately. Fix: open a feature request and link it with `fixes #N`.

**2. No test, though the template requires one that fails without the change.**
The template says: "Add tests that demonstrate the correct behavior of the change. Tests should fail without the change." The same rule appears in the org CONTRIBUTING.md under "Create a Pull Request": "Add tests that demonstrate that your code works." `tests/` has 0 matches for `is_json_response`. The existing `make_response` tests in `tests/test_basic.py` only cover `dict` and `list`, so they pass with or without this diff. Nothing would catch a regression where the call at `app.py:1230` goes back to `isinstance(rv, (dict, list))`. Fix: add one test that subclasses `Flask`, overrides `is_json_response` to accept some custom type, returns that type from a view, and asserts the response is JSON.

**3. The body's own example doesn't type-check, and the PR leaves Flask's typed API alone.**
- In `pr-body.md` the motivating example is `@app.get("/user") def get_user() -> User`. `Scaffold.get` is typed `Callable[[T_route], T_route]` with `T_route = TypeVar(bound=ft.RouteCallable)` (`src/flask/sansio/scaffold.py:39,296`). `RouteCallable` returns `ResponseReturnValue`, and `ResponseValue` (`src/flask/typing.py:12-20`) has no slot for arbitrary objects. So mypy rejects the decorator call for any return type the hook is meant to enable.
- `make_response(self, rv: ft.ResponseReturnValue)` at `app.py:1129` has the same problem.
- Flask ships `py.typed`, and CONTRIBUTING lists `mypy` as an essential check. As shipped, the feature only works for users who ignore type errors or annotate `-> t.Any`.

Fix: either widen the types in `typing.py` (another design decision for the issue in #1), or change the example so it doesn't claim this works.

## Nit

- **`@staticmethod` hook, unlike Flask's other overridable hooks.** `app.py:1271`: every public extension point on `Flask`/`App` is an instance method (`should_ignore_error` at `sansio/app.py:883`, `ensure_sync` at `app.py:966`, `make_default_options_response` at `app.py:953`). The only other `@staticmethod` in the package is private (`sansio/scaffold.py:656`). As a staticmethod, an override can't read `self.json` or `self.config`. For example, it can't ask the configured JSON provider which types it can encode, which is the obvious way to implement this hook. Make it a plain method.
- **The `make_response` docstring and error messages still say only dict/list.** The docstring lists accepted return types without mentioning the hook (`app.py:~1140-1184`). The `TypeError` messages at `app.py:1244` and `app.py:1252` still say "must be a string, dict, list, …". Add a `versionchanged:: 3.2` line to the `make_response` docstring pointing to `is_json_response`. The template asks for exactly this: "Add `.. versionchanged::` entries in any relevant code docs."

## Pre-existing

None.

The diff is already minimal (one call site plus a 3-line method body), so there's nothing to trim.
