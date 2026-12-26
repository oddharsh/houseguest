#!/usr/bin/env bash
# Test for skills/bumps/scripts/bumps.sh, and for the pins it watches.
#
#   bash tests/bumps.sh
#
# Runs bumps.sh against a stub gh that serves a small release history, and compares its output to
# literals. Then checks that every action and CI tool this repo pins has a row in
# .github/upstreams.json, so a new dependency can't arrive with nobody reading its notes. Prints
# the cases that differ and exits 1 if any do. Needs git and jq; touches no network.

set -u
ROOT=$(cd "$(dirname "$0")/.." && pwd)
W=$(mktemp -d); trap 'rm -rf "$W"' EXIT
export GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_NOSYSTEM=1
B="$ROOT/skills/bumps/scripts/bumps.sh"

cases=0 failed=0
miss() { failed=$((failed + 1)); printf 'FAIL %s\n' "$1"; }
same() {  # same <what> <got> <want>
  cases=$((cases + 1))
  [ "$2" = "$3" ] || miss "$1
  got:  $2
  want: $3"
}

# o/tool ships two packages from one repo, and backported 1.9.1 after 2.0.0. o/long fills page 1.
mkdir "$W/bin" "$W/gh"
jq -n '
  def r(t; d; b): {tag_name: t, published_at: (d + "T00:00:00Z"), draft: false, prerelease: false, body: b};
  [ r("tool_v1.9.1"; "2026-11-05"; "- Fix a crash"),
    r("tool_v2.10.0"; "2026-11-04"; "- Change the `--depth` default to 3\r\n- Read `run.sh` once\r\n\r\n- Speed up `path` lookups"),
    (r("tool_v2.11.0-rc.1"; "2026-11-04"; "- Not out yet") | .prerelease = true),
    r("other_v9.0.0"; "2026-11-03"; "- Another package"),
    r("tool_v2.9.0"; "2026-11-02"; "### Breaking\n- Rename `--deep` to `--depth`\n- Tidy the docs"),
    r("tool_v2.0.0"; "2026-11-01"; "- Add `--deep`"),
    r("tool_v1.9.0"; "2026-10-01"; null) ]' > "$W/gh/o_tool.1"
jq -n '[range(100; 0; -1) | {tag_name: "v1.\(.)", published_at: "2026-11-01T00:00:00Z", draft: false, prerelease: false, body: ""}]' > "$W/gh/o_long.1"
jq -n '[{tag_name: "v1.0", published_at: "2026-10-01T00:00:00Z", draft: false, prerelease: false, body: ""}]' > "$W/gh/o_long.2"
cat > "$W/bin/gh" <<EOF
#!/usr/bin/env bash
[[ "\$2" =~ ^repos/(.+)/(.+)/releases\?per_page=100\&page=([0-9]+)\$ ]] || { echo "stub gh: \$*" >&2; exit 1; }
cat "$W/gh/\${BASH_REMATCH[1]}_\${BASH_REMATCH[2]}.\${BASH_REMATCH[3]}" 2>/dev/null \\
  || { echo "gh: API rate limit exceeded (HTTP 403)" >&2; exit 1; }
EOF
chmod +x "$W/bin/gh"; export PATH="$W/bin:$PATH"

repo="$W/repo"; mkdir -p "$repo/.github" "$repo/a/b"; git init -q -b main "$repo"
echo 'tool --depth 2  # path' | tee "$repo/run.sh" > "$repo/a/b/deep.sh"
rows() { printf '%s\n' "$1" > "$repo/.github/upstreams.json"; git -C "$repo" add -A; }
bumps() { (cd "$repo" && bash "$B" "$@" 2>&1; echo "exit=$?"); }

rows '[{"name": "tool", "repo": "o/tool", "tag": "tool_v", "read": "2.0.0"},
       {"name": "long", "repo": "o/long", "tag": "v", "read": "1.0"},
       {"name": "current", "repo": "o/tool", "tag": "tool_v", "read": "2.10.0"}]'
same "the table: numeric order, page 2 read, the prerelease left out" "$(bumps)" \
"DEPENDENCY             READ       LATEST     UNREAD
tool                   2.0.0      2.10.0     2
long                   1.0        1.100      100
current                2.10.0     2.10.0     0
UNREAD: 102 releases across 2 dependencies
exit=0"

same "one row's notes: oldest first, marked, matched to files" "$(bumps tool)" \
"== tool 2.9.0 2026-11-02
BREAK   ### Breaking
BREAK   - Rename \`--deep\` to \`--depth\`
-       - Tidy the docs
HERE    \`--depth\` in 2 files: run.sh:1 a/b/deep.sh:1

== tool 2.10.0 2026-11-04
DEFAULT - Change the \`--depth\` default to 3
-       - Read \`run.sh\` once
-       - Speed up \`path\` lookups
HERE    \`--depth\` in 2 files: run.sh:1 a/b/deep.sh:1

RELEASES: 2 AFTER: 2.0.0
exit=0"

same "a repo with no row, from a backport published after the next major" \
  "$(bumps o/tool 1.9.1 2.0.0 --tag tool_v)" \
"== o/tool 2.0.0 2026-11-01
NEW     - Add \`--deep\`

RELEASES: 1 AFTER: 1.9.1
exit=0"

same "an unknown FROM is an error, never 'nothing new'" "$(bumps o/tool 1.9.9 2.0.0 --tag tool_v)" \
"bumps.sh: o/tool has no release tagged tool_v1.9.9; check the version and the tag prefix
exit=2"
same "so is an unknown TO" "$(bumps o/tool 1.9.1 3.0.0 --tag tool_v)" \
"bumps.sh: o/tool has no release tagged tool_v3.0.0 after tool_v1.9.1
exit=2"
same "a name with no row" "$(bumps nope)" "bumps.sh: no row named nope in .github/upstreams.json
exit=2"

rows '[{"name": "down", "repo": "o/down", "tag": "v", "read": "1.0"},
       {"name": "current", "repo": "o/tool", "tag": "tool_v", "read": "2.10.0"}]'
same "a failed lookup reads UNKNOWN, and the rows after it still print" "$(bumps 2>&1)" \
"DEPENDENCY             READ       LATEST     UNREAD
bumps.sh: couldn't read o/down's releases: gh: API rate limit exceeded (HTTP 403)
down                   1.0        UNKNOWN    UNKNOWN
current                2.10.0     2.10.0     0
UNREAD: 0 releases across 0 dependencies
exit=3"

# --- this repo's own pins ----------------------------------------------------------------
cd "$ROOT" || exit 1
pinned=$( { sed -nE 's/.*uses: ([^@ ]+)@.*/\1/p' .github/workflows/*.yml
            sed -nE 's/^([A-Za-z0-9._-]+)==.*/\1/p' .github/tools/requirements.txt
            jq -r '.devDependencies | keys[]' tests/package.json; } | sort -u)
same "the pins this test finds" "$(tr '\n' ' ' <<< "$pinned")" \
  "actions/checkout astral-sh/setup-uv oxlint ruff shellcheck-py uv "
same "pins with no row in .github/upstreams.json" \
  "$(comm -23 <(echo "$pinned") <(jq -r '.[].name' .github/upstreams.json | sort -u))" ""
# GitHub rejects Dependabot's npm PRs for files under .github (dependabot/dependabot-core#15721).
npm_dir=$(awk '/package-ecosystem: npm/ { npm = 1 } npm && /directory:/ { print $2; exit }' .github/dependabot.yml)
same "Dependabot watches oxlint's manifest, outside .github" \
  "$npm_dir $(jq -r '.devDependencies | has("oxlint")' ".$npm_dir/package.json" 2>&1)" "/tests true"
# Dependabot reads a workflow's uses: lines and the manifests it's pointed at, and nothing else here.
same "versions pinned in a workflow's run: line, where Dependabot can't see them" \
  "$(grep -nE 'run:.*[A-Za-z](@|==)[0-9]' .github/workflows/*.yml)" ""

printf '%d cases, %d failed\n' "$cases" "$failed"
[ "$failed" -eq 0 ]
