#!/usr/bin/env bash
# Test recon's flow for a bug seen only on a newer build (recon.md, "Regressions on a newer
# build") on a local repo with a known bad commit:
#   1. channels.sh with --prod on stable marks canary DIFFERS and lists the bad commit.
#   2. channels.sh with --prod on canary hides stable, the trap recon.md warns about.
#   3. git bisect run, with a repro script that follows recon.md's exit codes, names the bad
#      commit and skips a commit that doesn't build.
#   4. next.sh holds recon back on channels.sh's unfilled line and passes the filled one.
#
#   bash tests/regression.sh
#
# A stub gh answers the GitHub calls channels.sh makes from the local repo, so nothing touches
# the network. Prints the cases that differ and exits 1 if any do.

set -u
ROOT=$(cd "$(dirname "$0")/.." && pwd)
S="$ROOT/skills/oss-pr/scripts"
W=$(mktemp -d); trap 'rm -rf "$W"' EXIT
export GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_NOSYSTEM=1
export GIT_AUTHOR_NAME=t GIT_AUTHOR_EMAIL=t@example.com GIT_COMMITTER_NAME=t GIT_COMMITTER_EMAIL=t@example.com

cases=0 failed=0
miss() { failed=$((failed + 1)); printf 'FAIL %s\n' "$1"; }
same() {  # same <what> <got> <want>
  cases=$((cases + 1))
  [ "$2" = "$3" ] || miss "$1
  got:  $2
  want: $3"
}

# --- The repo: v1.0 is stable, canary carries the regression ---------------------------
R="$W/repo"; mkdir -p "$R/src"; cd "$R" || exit 1
git init -q -b main
at() {  # at <date> <message>: commit everything on that date
  git add -A
  GIT_AUTHOR_DATE="$1T00:00:00Z" GIT_COMMITTER_DATE="$1T00:00:00Z" git commit -q -m "$2"
  git rev-parse HEAD
}
printf '#!/usr/bin/env bash\nprintf "%%s" "$1"\n' > src/parse.sh
echo parse > README.md
c0=$(at 2026-11-01 "Add parse"); git tag v1.0
echo "parse prints its argument" >> README.md
c1=$(at 2026-11-03 "Document parse")
printf '#!/usr/bin/env bash\nprintf "%%s" "${1%% *}"\n' > src/parse.sh
c2=$(at 2026-11-05 "Trim input in parse")
printf '#!/usr/bin/env bash\nprintf "%%s" "${1%% *}"\nif then\n' > src/parse.sh
c3=$(at 2026-11-07 "Split parse into steps")
printf '#!/usr/bin/env bash\nprintf "%%s" "${1%% *}"\n' > src/parse.sh
c4=$(at 2026-11-09 "Speed up parse")
git branch canary "$c4"
git reset -q --hard "$c1"   # main (head) stops before the regression

# --- A gh that reads the local repo ------------------------------------------------------
mkdir -p "$W/bin"
cat > "$W/bin/gh" <<'EOF'
#!/usr/bin/env bash
# gh api <path> [--jq <filter>], answered from the git repo in GH_REPO_DIR.
[ "$1" = api ] || exit 1
path="$2"; filter="."; [ "${3:-}" = --jq ] && filter="$4"
cd "$GH_REPO_DIR" || exit 1
nf() { echo "gh: Not Found (HTTP 404)" >&2; exit 1; }
commit_json() {  # commit_json <sha>...
  for s in "$@"; do
    git log -1 --format='%H%x00%cI%x00%B' "$s" | jq -R -s 'split("\u0000") | {sha: .[0], commit: {message: (.[2] | rtrimstr("\n")), committer: {date: (.[1] | sub("\\+00:00$"; "Z"))}}}'
  done | jq -s .
}
q() { printf '%s' "$path" | tr '?&' '\n\n' | sed -n "s/^$1=//p" | head -1 | jq -R -r @uri | sed 's/%2F/\//g'; }
case "$path" in
  rate_limit) out='{"resources":{"core":{"remaining":5000,"reset":1795000000}}}' ;;
  repos/o/r) out='{"default_branch":"main"}' ;;
  repos/o/r/git/matching-refs/heads/) out=$(git for-each-ref --format='%(refname)' refs/heads | jq -R . | jq -s 'map({ref: .})') ;;
  repos/o/r/releases*) case "$path" in *releases/tags/*) nf ;; esac; out='[]' ;;
  repos/o/r/compare/*)
    range=${path#repos/o/r/compare/}; base=${range%...*}; head=${range#*...}
    ahead=$(git rev-list --count "$base..$head"); behind=$(git rev-list --count "$head..$base")
    status=diverged; [ "$ahead" = 0 ] && [ "$behind" = 0 ] && status=identical
    [ "$ahead" = 0 ] && [ "$behind" != 0 ] && status=behind; [ "$ahead" != 0 ] && [ "$behind" = 0 ] && status=ahead
    # shellcheck disable=SC2046  # one sha per word
    commits=$(commit_json $(git rev-list --reverse "$base..$head"))
    files=$(git diff --numstat "$base" "$head" | jq -R 'split("\t") | {filename: .[2], additions: (.[0] | tonumber), deletions: (.[1] | tonumber)}' | jq -s .)
    out=$(jq -n --arg s "$status" --argjson a "$ahead" --argjson c "$commits" --argjson f "$files" '{status: $s, ahead_by: $a, commits: $c, files: $f}') ;;
  repos/o/r/commits\?*)
    ref=$(q sha); p=$(q path); since=$(q since); page=$(q page)
    [ "${page:-1}" = 1 ] || { echo '[]'; exit 0; }
    n=$(q per_page)
    # shellcheck disable=SC2046
    out=$(commit_json $(git rev-list ${n:+-n "$n"} ${since:+--since="$since"} "$ref" -- ${p:+"$p"}))
    [ "$out" = "[]" ] && ! git rev-parse -q --verify "$ref^{commit}" >/dev/null && nf ;;
  repos/o/r/commits/*)
    s=$(git rev-parse -q --verify "${path#repos/o/r/commits/}^{commit}") || nf
    out=$(commit_json "$s" | jq '.[0]') ;;
  *) nf ;;
esac
printf '%s\n' "$out" | jq -r "$filter"
EOF
chmod +x "$W/bin/gh"
export PATH="$W/bin:$PATH" GH_REPO_DIR="$R"

short() { echo "${1:0:9}"; }
ch() { bash "$S/channels.sh" --repo o/r --prod "$1" --paths src > "$W/out" 2> "$W/err"; echo "rc=$?"; }

# --- 1. Prod on stable: canary differs, and the bad commit is listed -------------------
got=$(ch v1.0)
same "stable prod: channels.sh runs clean" "$got $(cat "$W/err")" "rc=0 "
same "stable prod: head has nothing on the paths" "$(grep -A3 '^## head' "$W/out" | grep VERDICT)" \
  "- VERDICT: SAME for this bug. None of its commits touch your paths, mention your terms, or change the package manifest."
same "stable prod: canary differs" "$(grep -A9 '^## canary' "$W/out" | grep VERDICT)" \
  "- VERDICT: DIFFERS. Get it (build branch canary from source at that commit) and run the repro."
same "stable prod: canary lists every commit on the paths, the bad one included" \
  "$(grep -A9 '^## canary' "$W/out" | sed -n 's/^    - \([0-9a-f]\{9\}\) .*/\1/p' | tr '\n' ' ')" \
  "$(short "$c4") $(short "$c3") $(short "$c2") "
same "stable prod: reproduce on prod and canary" "$(grep '^REPRODUCE ON:' "$W/out")" \
  "REPRODUCE ON: prod (v1.0), canary (branch canary @ $(short "$c4"))"
unfilled=$(grep '^- Reproduces on:' "$W/out")
same "stable prod: the recon line names both builds" "$unfilled" \
  "- Reproduces on: prod v1.0: <reproduces? yes/no>; canary branch canary @ $(short "$c4"): <yes/no> (3 relevant commit(s)); skipped: head (no relevant changes)"

# --- 2. Prod on canary: stable never shows up --------------------------------------------
got=$(ch canary)
same "canary prod: channels.sh runs clean" "$got $(cat "$W/err")" "rc=0 "
same "canary prod: only canary gets reproduced" "$(grep '^REPRODUCE ON:' "$W/out")" "REPRODUCE ON: prod (canary)"
same "canary prod: stable and its commit appear nowhere" "$(grep -c -e v1.0 -e "$(short "$c0")" "$W/out")" "0"

# --- 3. Bisect with recon.md's exit codes --------------------------------------------------
# 0 when the bug is absent, 1 when it shows, 125 when the commit doesn't build.
cat > "$W/repro.sh" <<'EOF'
#!/usr/bin/env bash
bash -n src/parse.sh 2>/dev/null || exit 125
[ "$(bash src/parse.sh "a b")" = "a b" ]
EOF
chmod +x "$W/repro.sh"
git checkout -q canary
"$W/repro.sh"; same "repro: the bug shows on canary" "$?" "1"
git checkout -q v1.0
"$W/repro.sh"; same "repro: stable is clean" "$?" "0"
git checkout -q "$c3"
"$W/repro.sh"; same "repro: the commit that doesn't build asks to be skipped" "$?" "125"
git checkout -q main
git bisect start canary v1.0 >/dev/null
# refs/bisect/bad ends on the first bad commit; the line git prints about it changes between versions.
log=$(git bisect run "$W/repro.sh" 2>&1)
first=$(git rev-parse -q --verify refs/bisect/bad)
git bisect reset >/dev/null 2>&1
same "bisect: names the commit that trimmed the input" "$first" "$c2"
[ "$first" = "$c2" ] || printf 'git bisect run said:\n%s\n' "$log"

# --- 4. next.sh reads the recon line -------------------------------------------------------
L="$R/.git/houseguest/main"; mkdir -p "$L"
printf 'VERDICT: UNINTENDED\nBasis: README says parse prints its argument\n' > "$L/intent.md"
recon() { printf 'DECISION: GO\nReason: regression on canary\n- AI policy: none found\n- Arrival: ARRIVAL: pr=CLEAR issue=CLEAR ai-notes=NONE\n%s\n' "$1" > "$L/recon.md"; }
recon "$unfilled"
same "next.sh: channels.sh's unfilled line keeps recon next" "$(bash "$S/next.sh" "$L" | head -2)" "NEXT: phase 1 recon (references/recon.md)
  why: recon.md's Reproduces on line still has unfilled results: reproduce on each listed build and replace every <yes/no>"
recon "- Reproduces on: canary yes (branch canary @ $(short "$c4")), prod no (v1.0); regression from $c2 (#12); trigger removed: gone"
same "next.sh: a filled regression line lets recon hold" "$(bash "$S/next.sh" "$L" | head -2)" "NEXT: phase 2 style fingerprint (references/style.md)
  why: style.md missing: run oss-pr phase 2 (style fingerprint)"

echo "$cases cases, $failed failed"
[ "$failed" = 0 ]
