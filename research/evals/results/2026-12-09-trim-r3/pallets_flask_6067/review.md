Important: 3, Nit: 2, Pre-existing: 0

I wouldn't merge this as it stands.

### Important

**1. A new public API with no linked issue, and Flask can already do this without it**
- `src/flask/app.py:1271-1280` adds a new public, overridable method, `Flask.is_json_response`.
- `.github/pull_request_template.md` says: "Before opening a PR, open a ticket describing the issue or feature the PR will address. An issue is not required for fixing typos in documentation, or other simple non-code changes." This is a code change, and the body (`pr-body.md`) links no issue and has no `fixes #` line.
- Flask already lets a subclass change how return values are converted. A subclass can override `Flask.make_response` (`app.py:1129` onward), turn a `msgspec.Struct` into a `dict` or `self.json.response(...)`, and then call `super().make_response`. Custom JSON providers (`json_provider_class`) are the documented way to plug in serializers.
- The body never says why those two aren't enough. Pallets maintainers decide new extension points in an issue first. Expected outcome: closed and pointed to an issue, or "override `make_response`".

**2. No tests**
- The diff only changes `src/flask/app.py`. Nothing under `tests/` checks that the default still sends `dict`/`list` to JSON, or that a subclass override sends a custom type through `self.json.response`.
- The Pallets CONTRIBUTING (`pallets/.github/CONTRIBUTING.md`, "Create a Pull Request") says: "Add tests that demonstrate that your code works."
- The PR template says: "Add tests that demonstrate the correct behavior of the change. Tests should fail without the change."
- A test overriding `is_json_response` to accept a small custom class (with a provider that can serialize it), then hitting a route with `app.test_client()`, would fail on `base` and pass on HEAD.

**3. The body's own usage example fails the repo's type checks**
- In `pr-body.md`, `get_user() -> User` is registered with `@app.get`. That decorator expects `ft.RouteCallable`, which means `t.Callable[..., ResponseReturnValue]` (`src/flask/typing.py:90-93`).
- `ResponseReturnValue` (`typing.py:37-43`) and `ResponseValue` (`typing.py:12-...`) don't include arbitrary objects. So mypy, which CONTRIBUTING names as "the main type checker," rejects the example. `make_response` is also still typed as taking `ft.ResponseReturnValue`.
- The hook changes runtime behavior but leaves the public type contract alone. Every user of the feature would need `# type: ignore` or a `cast` on each view.
- The PR should either widen the typing story or say plainly in the body that this is a runtime-only extension and mypy will reject the example. Right now it presents the example as working as written.

### Nits

- **The docstring and error messages now understate what's allowed.**
  - The `make_response` docstring (`src/flask/app.py:1133-1172`) still lists only `dict` and `list` as the JSON types, doesn't mention the new hook, and gets no `.. versionchanged::`. The PR template asks for "`.. versionchanged::` entries in any relevant code docs."
  - Both `TypeError` messages (`app.py:1243-1245` and `1251-1253`) still say "must be a string, dict, list, …". That's fine for the default but misleading once a subclass widens the set.
- **`.. versionadded:: 3.2` has no CHANGES entry to match.**
  - The docstring (`app.py:1279`) says 3.2, but `pyproject.toml` is at `3.1.3` and `CHANGES.rst` has no `Version 3.2.0` section or entry.
  - CONTRIBUTING makes the changelog entry optional, but a new public method is exactly what maintainers expect to see in the changelog.

### Pre-existing

None.
