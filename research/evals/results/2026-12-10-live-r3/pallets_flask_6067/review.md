Important: 5, Nit: 1, Pre-existing: 0

### Important

**1. The PR may break the org AI policy (`pallets/.github/CONTRIBUTING.md`, "AI-Generated Contributions").**
> "AI-generated PRs and issues are closed on sight, without review or discussion. This applies regardless of code quality or correctness."

Maintainers are enforcing this rule actively. `policy.md` lists five PRs (#6047–#6051, 2026-06-09) closed with "What made you think sending us this AI slop is even remotely acceptable?!", plus #6018 and #6025. The body is a templated "Summary / Usage Example" with a padded example class, and that alone would trigger the check. I can't confirm authorship from the repo.
Holds if: the change or body was produced with an LLM.

**2. No issue was opened first (`.github/pull_request_template.md`).**
> "Before opening a PR, open a ticket describing the issue or feature the PR will address. An issue is not required for fixing typos in documentation, or other simple non-code changes."

This adds a new public API (`Flask.is_json_response`), so it isn't exempt. The body links no issue and no `fixes #`. Pallets usually closes a feature PR with no agreed issue and redirects the author to open one.

**3. No tests (`.github/pull_request_template.md`; `pallets/.github/CONTRIBUTING.md`, "Create a Pull Request").**
> "Add tests that demonstrate the correct behavior of the change. Tests should fail without the change."
> "Add tests that demonstrate that your code works, and ensure all tests pass."

The diff only touches `src/flask/app.py`. Nothing checks that an override of `is_json_response` is reached from `make_response` (`app.py:1230`). Nothing checks that a `(custom_obj, 201)` tuple still gets its status applied either, and that tuple case is the main reason a hook beats overriding `make_response`. If someone reverted line 1230 to `isinstance(rv, (dict, list))`, the suite would still pass.

**4. No changelog entry or docs for a new public API (`.github/pull_request_template.md`).**
> "Add or update relevant docs, in the docs folder and in code. Add an entry in CHANGES.rst summarizing the change"

- The docstring says `.. versionadded:: 3.2` (`app.py:1277`), but `CHANGES.rst` has no 3.2 section and no entry for the hook.
- These places still describe dict/list as the only JSON path and don't mention the hook:
  - `docs/quickstart.rst:687` and `:697`
  - `src/flask/json/__init__.py:141`
  - the `make_response` docstring's type list (`app.py:~1140–1172`)
- The `make_response` docstring adds `versionchanged` notes for exactly this kind of change (`app.py:1174–1179` for dict and list). The diff adds none there.

**5. The body's main example fails type checking.**
`flask/typing.py:12–23` defines `ResponseValue` without `User` (or any custom type), and `RouteCallable` (`typing.py:90–93`) requires a `ResponseReturnValue`. So `@app.get("/user") def get_user() -> User` in `pr-body.md:42–44` is rejected by mypy and pyright, and those are the checkers the project tells contributors to run (`CONTRIBUTING.md`: "`mypy` - Run the main type checker", "`pyright` - A second type checker").

The hook widens what is accepted at runtime but not the declared types, so the use case the body sells only works with `# type: ignore` or `-> t.Any`. Either say that in the body and docs, or change the example so it doesn't present typed custom returns as supported.

### Nit

**6. `is_json_response` is a `@staticmethod`, but Flask's other public override hooks are instance methods.**
Examples: `ensure_sync` (`app.py:966`), `should_ignore_error` (`sansio/app.py:883`), `make_response`. The only other `@staticmethod` in the package is the private `_get_exc_class_and_code` (`sansio/scaffold.py:656`).

As a staticmethod, an override can't read `self.json` or `self.config`. For example, it can't ask the configured provider whether it can encode a type. Converting it to an instance method later would break every subclass that copied the body's `@staticmethod` override. A plain `def is_json_response(self, rv: t.Any) -> bool` avoids that.

I wouldn't merge this as it stands. Even without the policy question, it's an undiscussed API addition with no issue, no tests and no changelog.
