#!/usr/bin/env bash
# Test that gather.sh tells a PR that landed by hand from one the maintainers turned down.
#
#   bash tests/gather.sh
#
# GitHub calls both CLOSED. A stub gh serves closed PRs whose comments copy the wording seen on
# nodejs/node and driceroland/Search, so no case touches the network. Prints the cases that
# differ and exits 1 if any do.

set -u
ROOT=$(cd "$(dirname "$0")/.." && pwd)
W=$(mktemp -d); trap 'rm -rf "$W"' EXIT

cases=0 failed=0
miss() { failed=$((failed + 1)); printf 'FAIL %s\n' "$1"; }
same() {  # same <what> <got> <want>
  cases=$((cases + 1))
  [ "$2" = "$3" ] || miss "$1
  got:  $2
  want: $3"
}

mkdir -p "$W/bin" "$W/pr"
pr() {  # pr <number> <comment author> <association> <body>: a PR closed on 2026-11-02, with that comment
  jq -n --argjson n "$1" --arg who "$2" --arg as "$3" --arg body "$4" '{number: $n, title: "PR \($n)", state: "CLOSED",
    createdAt: "2026-11-01T00:00:00Z", closedAt: "2026-11-02T00:00:00Z", mergedAt: null, isCrossRepository: true,
    author: {login: "dev"}, url: "u/\($n)", repository: {nameWithOwner: "o/r"},
    comments: [{author: {login: $who}, authorAssociation: $as, createdAt: "2026-11-02T00:00:00Z", body: $body}]}' > "$W/pr/$1"
}
later() {  # later <number> <body>: one more comment, after the PR closed
  jq --arg body "$2" '.comments += [{author: {login: "fan"}, authorAssociation: "NONE", createdAt: "2026-11-03T00:00:00Z", body: $body}]' \
    "$W/pr/$1" > "$W/p" && mv "$W/p" "$W/pr/$1"
}
A=ebd52388a4b9c5887cf5a284067fb5f8032a7ae1 B=4889fb0a4373f295f413dda7d0159d72e5b338fc
cat > "$W/bin/gh" <<EOF
#!/usr/bin/env bash
case "\$*" in
  "repo view --json"*) exit 1 ;;
  "api user"*) echo dev ;;
  "issue view"*) echo "gh: not in this test" >&2; exit 1 ;;
  "issue list"*) echo '[]' ;;
  # gh pr list reads at most 100 comments, so the stub leaves them out: only pr view has them all.
  "pr list"*) jq -s 'map(del(.comments))' "$W/pr/"* ;;
  "pr view 99 "*) [ -z "\${GH_FAIL:-}" ] || { echo "gh: HTTP 502" >&2; exit 1; }; cat "$W/pr/99" ;;
  "pr view "*) cat "$W/pr/\$3" ;;
  *"timelineItems(first:100"*) jq -s '{timelineItems: {pageInfo: {hasNextPage: false}, nodes: map({__typename: "CrossReferencedEvent",
      createdAt: "2026-11-01T00:00:00Z", source: (. + {__typename: "PullRequest", comments: {nodes: .comments}})})}}' "$W/pr/"* ;;
  *"p1: pullRequest"*) echo '{"p1": {"number": 1, "mergedAt": null, "closedAt": "2026-11-02T00:00:00Z", "timelineItems": {"pageInfo": {"hasNextPage": false},
      "nodes": [{"createdAt": "2026-11-05T00:00:00Z", "source": {"__typename": "Issue", "number": 50, "title": "Still broken", "url": "u/50",
        "state": "OPEN", "createdAt": "2026-11-05T00:00:00Z", "repository": {"nameWithOwner": "o/r"}}}]}}}' ;;
  *DISCUSSION*) echo '{"data": {"repository": {"hasDiscussionsEnabled": false}, "search": {"nodes": []}}}' ;;
  *) echo "gh: unexpected call: \$*" >&2; exit 1 ;;
esac
EOF
chmod +x "$W/bin/gh"
export PATH="$W/bin:$PATH"

run() { bash "$ROOT/skills/oss-pr/scripts/gather.sh" --repo o/r --search-only --q pipe "$@" > "$W/out" 2> "$W/err"; }
part() { awk -v h="## $1" '/^## / { on = index($0, h) == 1 } on' "$W/out"; }  # part <heading>: that section
states() { part "$1" | sed -n -E 's/^- (PR )?#([0-9]+) \[([A-Z]+)\].*/\2 \3/p' | tr '\n' ',' ; }

# --- One landed, one rejected, one that mentions another PR landing ----------------------
pr 1 commit-bot COLLABORATOR "Landed in $A...$B"
later 1 "Thanks, this is great!"
pr 2 maint MEMBER "We don't want this in core."
pr 3 maint MEMBER "Closing in favor of #1, which landed in ebd52388a4b9."
run --issue 7
same "the match list labels the landed PR" "$(states 'PRs matching')" "1 LANDED,2 CLOSED,3 CLOSED,"
same "the rejection list holds only the other two" "$(part 'PRs matching' | sed -n '/^Last comment/,$p' | sed '/^$/d')" \
"Last comment on each closed, unmerged match (likely the rejection reason):
- #2 **maint** (MEMBER): We don't want this in core.
- #3 **maint** (MEMBER): Closing in favor of #1, which landed in ebd52388a4b9."
same "PRs mentioning the issue are labeled" "$(states 'PRs mentioning')" "1 LANDED,2 CLOSED,3 CLOSED,"
same "PRs linked to the issue are labeled" "$(states 'Work linked')" "1 LANDED,2 CLOSED,3 CLOSED,"
same "what links to a landed fix is followed" "$(part 'Work linked' | grep '<-')" \
  "- #1 <- issue #50 [OPEN] Still broken, opened 2026-11-05, after #1 merged u/50"

bash "$ROOT/skills/oss-pr/scripts/gather.sh" --repo o/r > "$W/out" 2> "$W/err"
same "your own PRs: only the ones turned down get a reason" "$(part 'Your PRs' | grep -E '^ *- ')" \
"- #1 [LANDED] PR 1 u/1
- #2 [CLOSED] PR 2 u/2
- #3 [CLOSED] PR 3 u/3
  - why #2 closed, last word from **maint**: We don't want this in core.
  - why #3 closed, last word from **maint**: Closing in favor of #1, which landed in ebd52388a4b9."

run --as-of 2026-11-01T12:00:00Z
same "a replay from before the landing reads it as open" "$(states 'PRs matching')" "1 OPEN,2 OPEN,3 OPEN,"

# --- Wordings ------------------------------------------------------------------------------
rm "$W/pr/"*
pr 10 maint MEMBER 'This landed in cbe558587f6 together with #66863, so I'"'"'m closing it.'
pr 11 maint OWNER 'landed on main as cbaa20a6, it'"'"'ll be in the next update. thanks a lot!'
pr 12 maint CONTRIBUTOR 'Landed in https://github.com/o/r/commit/d89041a063254726ac641866df20bafaa1972f92'
pr 13 maint MEMBER $'CI is green.\n\nLanded in `6be178e8d960`'
pr 20 maint OWNER 'i landed #2728 with your two findings in it (5f3bf15e, you'"'"'re credited)'
pr 21 maint OWNER 'going to pass on this one. the fix you found along the way is landed in your name (4102aceb)'
pr 22 maint MEMBER '#68085 landed in 5b2ec3fa020a, so this is no longer needed.'
pr 23 maint MEMBER 'This never landed in cb05e4d0c2 in the end.'
pr 24 maint MEMBER $'> Landed in 5b2ec3fa020a\n\nThat was the other PR.'
pr 25 passerby NONE 'Landed in 5b2ec3fa020a'
pr 26 maint MEMBER 'Landed in #68085.'
run
same "landing comments, and near misses" "$(states 'PRs matching')" \
  "10 LANDED,11 LANDED,12 LANDED,13 LANDED,20 CLOSED,21 CLOSED,22 CLOSED,23 CLOSED,24 CLOSED,25 CLOSED,26 CLOSED,"

# --- Unreadable comments -----------------------------------------------------------------
rm "$W/pr/"*
pr 2 maint MEMBER "No."
pr 99 commit-bot COLLABORATOR "Landed in $A"
GH_FAIL=1 run; rc=$?
same "unreadable comments read as unknown, never as a rejection" "$rc $(part 'PRs matching' | grep '^- #99: ')" "3 - #99: LOOKUP FAILED"
run; rc=$?
same "and the same PR reads LANDED once they load" "$rc $(states 'PRs matching')" "0 2 CLOSED,99 LANDED,"

echo "$cases cases, $failed failed"
[ "$failed" -eq 0 ]
