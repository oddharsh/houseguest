Important: 1, Nit: 3, Pre-existing: 0

## Important

**Targets the wrong branch for a bug fix**

- The change is opened against `main`. In this tree, `CHANGES.rst:1-4` starts with "Version 3.2.0 / Unreleased", which is the feature line.
- The org rule says bug fixes go to `stable`. `pallets/.github/CONTRIBUTING.md:29-31`: "To work on a bug or documentation fix, switch to the 'stable' branch". `CONTRIBUTING.md:107-109`: "The 'stable' branch is the target for bug and documentation fixes, otherwise the target is 'main'."
- Issue 6093 is a bug report. IPv6 `SERVER_NAME` in `app.run` and IPv6 hosts in `session_transaction` both break on 3.1.x.
- Concrete fix: rebase onto `stable` and retarget with `--base stable`. The touched lines in `src/flask/app.py:721-751` and `src/flask/testing.py:179-183` need checking against `stable`, since `t.cast(str, host)` may read differently there.
- I couldn't check this offline: the clone only has the `base` tag and the `pr` branch, so I can't see whether a `stable` branch with a 3.1.x changelog exists.

## Nits

- **Title has an unclosed backtick.** "Fix \`.partition(":") usage on potential IPv6 addresses" renders wrong in the queue. "Fix IPv6 hosts in `run` and `session_transaction`" puts the symptom first.
- **The body doesn't show what breaks.** "Replace them with alternatives" leaves the reviewer to work it out. Two sentences would do it:
  - `SERVER_NAME = "[::1]:8080"` used to give `sn_host = "["` and `int("::1]:8080")` raised `ValueError`.
  - `session_transaction(base_url="http://[::1]:8000/")` stored the cookie under domain `"["`, so the next request never sent it back.
- **`t.cast(str, host)` removal at `src/flask/app.py:751` is a drive-by.** Mypy and pyright should both narrow `host` to `str` after the `if not host:` block, so it's probably safe. It still isn't needed for the IPv6 fix, and the body doesn't mention it. Drop it, or say in one line that the typing checks pass without it.

## Checked and fine

- Port handling: `"localhost:0"` still gives port 0 through `is not None`. `"localhost:"` still falls back to 5000. A non-numeric port still raises `ValueError`, only with a different message.
- The `sn_port` value is now already an `int`, so removing the `int(sn_port)` call is correct.
- `urlsplit(...).hostname` lowercases the host. That's harmless for binding and for cookie domains.
- The new `test_session_transaction_ipv6` should fail on base for the reported reason: the cookie is stored under `"["` and the GET looks up `"::1"`, so the response is `"None"`. I reasoned this through; I didn't run it.
- The new `run` parametrize case `"[::1]:8080" -> ("::1", 8080)` covers the other call site.
- Changelog: optional per `CONTRIBUTING.md:102` ("Adding a changelog entry is optional, a maintainer will write one"), so the missing entry isn't a finding.
- AI policy (`CONTRIBUTING.md:22`): nothing in the diff or the template-style body points to generated text, so no finding.

Would merge once it's retargeted to `stable`.

### Teaching note

Both bugs came from the same hidden assumption: a `host:port` string splits cleanly on its first colon. IPv6 literals break that, because the brackets hold colons of their own. The fix moves parsing to a standard-library parser (`urlsplit`) that knows the bracket rule. Werkzeug's own test client parses hosts the same way, so the two now agree. That's the find-and-replace lens: one implicit parsing shape (`.partition(":")` on a host) repeated across files, replaced by one canonical parser.

To check yourself:

Background: a find-all sentence names the repeated shape precisely enough that a grep or a reviewer can find every instance, plus the test that proves the replacement holds. This PR fixed 2 call sites that the issue named. It didn't say whether others exist.

Where to look: grep `src/flask` for `partition(":")`, `split(":")`, and `rpartition(":")` applied to anything named `host`, `server_name`, or `netloc`. Then look at how `SERVER_NAME` gets compared to the request host in subdomain matching.

Write the find-all sentence for this bug class, including the oracle that would prove every replaced site handles `[::1]:8080`.

Hint: start from the input, not the code. Any string a user can set to `[::1]:8080` is a candidate site.
