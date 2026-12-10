Important: 4, Nit: 3, Pre-existing: 0

### Important

**Policy: AI-generated contributions get closed on sight**

- Pallets' org `CONTRIBUTING.md:22-25` says: "AI-generated PRs and issues are closed on sight, without review or discussion. This applies regardless of code quality or correctness." Maintainers are enforcing it right now. ThiefMaster closed #6047 through #6051 on 2026-06-09 with the same "AI slop" comment, and davidism closed #6018 and #6025 on the same grounds.
- The body has 2 tells a maintainer would notice. It uses an em dash ("dict and list — same behavior as before") and generic `### Summary` / `### Usage Example` headings that the repo's PR template doesn't ask for.
- If any part of the code or body was drafted with an agent, this PR gets closed no matter how good the patch is, so no other finding matters. If it was written by hand, rewrite the body in the author's own words so it doesn't trip the filter.

**Process: no issue, and the feature-request question goes unanswered**

- `.github/pull_request_template.md:2-4` says: "Before opening a PR, open a ticket describing the issue or feature the PR will address." The body links no issue.
- `.github/ISSUE_TEMPLATE/feature-request.md:12-14` asks: "Is this problem solvable without changes to Flask, such as by subclassing or using an extension?" Today it is. A subclass can override `make_response` (`src/flask/app.py:1129`) and send `msgspec.Struct` to `self.json.response(rv)` before calling `super()`.
- The hook does earn something the override doesn't. Tuple returns such as `return User(...), 201` get unpacked at `app.py:1190-1208` before the type check. That means an override has to repeat the tuple logic, while `is_json_response` gets it for free.
- That's the argument a maintainer needs to see, and the body never makes it. Without an issue that agrees on the design, a new public API on `Flask` is a likely close.

**Tests: none**

- `CONTRIBUTING.md:100` says "Add tests that demonstrate that your code works," and the PR template says "Tests should fail without the change."
- The diff touches only `src/flask/app.py`. Nothing checks that a subclass override is honored for a bare return or for a tuple return like `(obj, 201)` and `(obj, {"X": "y"})`.
- Nothing checks that the default still rejects an unsupported type with the `TypeError` at `app.py:1249`.

**Docs: they still say JSON means dict or list only**

The PR template says "Add or update relevant docs, in the docs folder and in code." After this change, 4 places still describe the old behavior:

- `src/flask/app.py:1145-1149`: the `make_response` docstring lists only `dict` and `list` as JSON-serialized. It needs a mention of `is_json_response` and a `.. versionchanged::` entry. The template asks for those explicitly.
- `src/flask/app.py:1243-1246` and `:1251-1254`: both `TypeError` messages say the return type "must be a string, dict, list, ..." Those messages are still true for a default app. They're misleading for an app whose override is the reason a type was accepted or rejected.
- `docs/quickstart.rst:687` and `:697`: "If it's a dict or list, a response object is created using jsonify."
- `CHANGES.rst`: there's no entry. Its top section is the released `3.1.3`, with no Unreleased `3.2.0` section for this to go under. That makes the `versionadded:: 3.2` at `app.py:1277` hard to place. If the PR is based on `stable`, a feature belongs on `main` (`CONTRIBUTING.md:107-109`).

### Nits

- **Hook shape (`app.py:1271`).** `is_json_response` is a `@staticmethod`, while Flask's override hooks are instance methods, for example `should_ignore_error(self, error)` at `sansio/app.py:883`. With a staticmethod, an override that wants `self.config` or `self.json` has to change the signature. Making it a plain method costs nothing.
- **Typing gap.** `ft.ResponseReturnValue` (`typing.py:37`) and `RouteCallable` (`typing.py:90`) don't widen. The body's own example, `def get_user() -> User` under `@app.get`, fails mypy, and mypy is the first check `CONTRIBUTING.md:77` lists. The body should name this limit, or the example should drop the `-> User` annotation.
- **The example's provider.** It calls `self._prepare_response_obj`, which is private. A maintainer may push back on a public extension story that leans on a private helper.

### Lean

Nothing to trim. The diff is 10 lines, and the hook is the smallest version of the feature. The open question is whether the feature should exist at all (rung 1 of the ladder), which is the process finding above.

I wouldn't merge this as it stands: there's no issue, no tests, and no doc updates. The AI policy would close it before anyone reads the code.

---

**Teaching note.** The core question in this review is "is this already solvable by subclassing?" That's rung 1 of the lean ladder ("does it need to exist?"), and Flask's feature-request template asks it outright. The test is whether the hook buys something the existing extension point can't do cheaply. Here, the thing it buys is the tuple unpacking at `app.py:1190`. The same question comes up whenever someone adds a hook beside an overridable method: the new hook has to earn a place the override can't fill.

To check yourself:

Some background first. `make_response` handles a tuple return in 2 stages: it unpacks `(body, status)` at lines 1190-1208, then classifies `body` at line 1219 and below. A subclass that overrides `make_response` sees the raw `rv` before either stage runs.

Trace what a 4-line override has to do with `return User(...), 201`, compared with what `is_json_response` has to do.

Which branch of `make_response` would the override have to copy to support the tuple case?

Hint: start from what `isinstance(rv, msgspec.Struct)` returns when `rv` is a 2-tuple.
