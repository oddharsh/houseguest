I'd request changes on this PR. The code itself is fine: `is_json_response` runs after the tuple is unpacked, so `(obj, 201)` and `(obj, headers)` still work, and the default keeps the old `dict`/`list` behavior. The problem is everything a new public API needs, which the PR doesn't include.

Important: 3, Nit: 1, Pre-existing: 0

## Important

### Process: required parts of a feature PR are missing

**1. No tests for a new public hook.** `src/flask/app.py:1271-1279` adds `Flask.is_json_response` and the diff changes no test file.
- The PR template (`.github/pull_request_template.md`) says: "Add tests that demonstrate the correct behavior of the change. Tests should fail without the change."
- The org `CONTRIBUTING.md` says: "Add tests that demonstrate that your code works."
- The obvious test is missing: subclass `Flask`, override `is_json_response` to accept a dataclass, return one from a view, and assert the JSON body comes back. Without the override, `make_response` raises `TypeError` at `app.py:1249`. That test would sit next to `test_response_types` and `test_json_dump_dataclass` in `tests/test_basic.py`.

**2. No linked issue for a new public API, and no reason given for why existing tools fall short.**
- The PR template opens with: "Before opening a PR, open a ticket describing the issue or feature the PR will address. An issue is not required for fixing typos … or other simple non-code changes." This is a public API change, and the body links no ticket.
- The body never says why the two ways to do this today aren't enough:
  - return `app.json.response(user)` from the view, or
  - override `Flask.make_response` in the same subclass the example already defines.
- The maintainer is being asked to commit to a new public name (`versionadded:: 3.2`) without the design discussion the template requires first.
- Holds if: no issue for this feature existed when the PR opened (I can't check that offline).

### Typing: the documented use doesn't type-check

**3. The body's own example fails mypy and pyright.**
- `@app.get("/user") def get_user() -> User` is checked against `T_route = t.TypeVar("T_route", bound=ft.RouteCallable)` (`src/flask/sansio/scaffold.py:39`).
- `RouteCallable` requires a return of `ResponseReturnValue` (`src/flask/typing.py:90-93`). Its parts, `ResponseValue` (`typing.py:12-23`) and the tuples at `typing.py:37-43`, cover only `Response`, `str`, `bytes`, `list`, `Mapping`, iterators and WSGI apps.
- A `msgspec.Struct` (or `pydantic.BaseModel`) return value is outside that bound, so the type checker rejects the decorator call.
- The hook widens what works at runtime but not what the shipped types allow. Every user of the feature in a typed codebase hits an error or needs a `# type: ignore`. Flask ships typed and runs mypy and pyright (`tox run -e typing`), so a public extension point whose example doesn't pass them is unfinished.

## Nit

- **Docs and changelog not updated.** The `make_response` docstring (`app.py:1133-1183`) still lists `dict`/`list` as the only JSON types and doesn't mention the new hook. There's also no `CHANGES.rst` entry, although the docstring says `versionadded:: 3.2` and `CHANGES.rst` has no 3.2 section yet (top is 3.1.3, and `pyproject.toml` says `3.1.3`). The changelog is optional under CONTRIBUTING, so on its own this wouldn't block the merge.

## AI policy

`pallets/.github/CONTRIBUTING.md:22` says AI-generated PRs "are closed on sight, without review or discussion," and maintainers recently closed #6047–#6051 and #6018 on that basis. Nothing in this diff or body clearly shows AI authorship, so I haven't counted it as a finding. If it was AI-drafted, though, that alone gets it closed, whatever the three issues above.
