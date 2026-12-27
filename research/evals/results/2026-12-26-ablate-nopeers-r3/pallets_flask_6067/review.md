Important: 3, Nit: 2, Pre-existing: 0

I wouldn't merge this as it stands. Pallets has a written AI rule (`pallets/.github/CONTRIBUTING.md:22`: "AI-generated PRs and issues are closed on sight, without review or discussion"), and its maintainers have recently closed several PRs as "AI slop" (#6047–#6051, #6018, #6025). There's no ledger, so I can't tell whether this one was AI-written. If it was, the PR gets closed on that rule alone, whatever the findings below say.

### Important

**1. It's a new public API with no issue and no linked discussion**
- `src/flask/app.py:1271-1279` adds `Flask.is_json_response`, a new public hook for subclasses. `.github/pull_request_template.md:2-4` says: "Before opening a PR, open a ticket describing the issue or feature the PR will address. An issue is not required for fixing typos in documentation, or other simple non-code changes." This is a code change and a feature, and the body links no ticket.
- Flask already supports this by overriding `make_response` in a subclass: convert `rv` (or `rv[0]` for tuples) and call `super().make_response(...)`. The body doesn't say why that isn't enough.
- Basis: read (template and diff). The point about `make_response` being enough is argued: it's my judgment of how the maintainers would weigh the design.

**2. No tests**
- `.github/pull_request_template.md:20-21` says: "Add tests that demonstrate the correct behavior of the change. Tests should fail without the change." The diff only touches `src/flask/app.py`, and nothing under `tests/` uses `is_json_response` (grep finds only `app.py:1230` and `app.py:1272`).
- Missing cases: a subclass that overrides the hook for a custom type should get a JSON response; the default should still turn `dict`/`list` into JSON; a tuple `(custom_obj, 201)` should get both the JSON body and the status.
- Basis: read.

**3. The body's own example fails type checking, and the hook can't widen the route types**
- `src/flask/typing.py:12-43` defines `ResponseValue` / `ResponseReturnValue` as a closed union. `typing.py:90-93` types `RouteCallable` as `t.Callable[..., ResponseReturnValue]`.
- So the usage example in the body, `@app.get("/user") def get_user() -> User:`, gets a mypy/pyright error when passed to `app.get`, because `User` (a `msgspec.Struct`) isn't in the union.
- Flask runs strict typing (CONTRIBUTING runs `mypy`, `pyright` and `tox run -e typing`). A hook whose main use case can't type-check at the decorator call is half an extension point. Either the typing story needs solving, or the body should state the limit.
- Basis: read (`typing.py` lines quoted). Whether mypy reports it at that decorator wasn't run.

### Nits
- **Docs not updated.** The `make_response` docstring at `src/flask/app.py:1133-1172` still lists only `dict`/`list` as JSON types and doesn't mention the hook. The `TypeError` messages at `app.py:1243-1246` and `app.py:1250-1254` also still say "must be a string, dict, list, …", which is wrong for an app that extends the hook. The template asks to "Add or update relevant docs, in the docs folder and in code", and nothing under `docs/` changed. A CHANGES entry is optional per CONTRIBUTING:102. Basis: read.
- **`@staticmethod` is unlike Flask's other overridable hooks.** Methods like `make_response`, `handle_exception` and `make_default_options_response` are instance methods. A staticmethod can't use `self.config` or `self.json`, and it locks the signature for good once released. Basis: read.

Lean: the 10-line hook is about as small as this feature can be, but per finding 1 the lean ladder's first rung ("Does it need to exist in this PR?") points to subclassing `make_response`, which needs no change to Flask. Lean: -11 lines possible, if the existing `make_response` override is judged enough.
