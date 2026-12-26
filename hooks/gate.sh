#!/usr/bin/env bash
# PreToolUse gate for `gh pr create`, or a Gerrit upload, on repos you don't own.
#
# Blocks (exit 2) until the oss-pr ledger shows recon said GO, the blind intent
# check found no deliberate choice in the way, a style note exists, a proof and the
# final check both passed on the current HEAD, and the review loop stopped: every
# condition skills/oss-pr/scripts/next.sh checks. Stays silent everywhere else: other commands,
# repos that aren't forks, and your own repos (room.sh says own: your gh login, or the rooms
# file), where only a recon that said PRIVATE still blocks. Before a PR or issue goes to anyone else's
# repo, from any directory, it runs arrival.sh and blocks when a bot would close or flag it, or when the
# repo has text addressed to AI agents: the user decides before it opens, not after. Past that, a
# `gh issue create` from a branch with a ledger gets only the title check. A `gh pr merge` of a PR whose branch has a ledger runs
# skills/oss-pr/scripts/merge.sh, and `gh pr merge --auto` is blocked outright.
# A user who explicitly wants to skip can prefix the command with HOUSEGUEST_SKIP=1.

input=$(cat)
cmd=$(printf '%s' "$input" | jq -r '.tool_input.command // empty')
cwd=$(printf '%s' "$input" | jq -r '.cwd // empty')

# Where a command word starts and ends, defined once for every matcher below. A word also starts
# inside a subshell or a quoted script, or after a path: $(gh ...), (gh ...), bash -c "gh ...",
# /opt/homebrew/bin/gh. A command ends at ; & | or a newline (a backslash-newline continues it),
# so each line of $commands is one.
B=$'(^|[;&|(`"\'/[:space:]])' E=$'([;&|)`"\'[:space:]]|$)'
# git with any options before its subcommand: `git -C dir push`, `git -c name=value push`. Every git
# matcher below starts with $GIT. Until 2026-12-26 each spelled its own and knew at most one -C, so the
# `git -c core.hooksPath=/dev/null push` that Claude Code's /steward watch writes passed a PRIVATE recon.
WORD=$'([^[:space:]"\']|"[^"]*"|\'[^\']*\')+'
GIT="git([[:space:]]+((-[Cc]|--(git-dir|work-tree|namespace|config-env))[[:space:]]+$WORD|-[^Cc[:space:]]$WORD|-[^Cc[:space:]]))*"
commands=$(c=${cmd//$'\\\n'/ }; printf '%s' "$c" | tr ';&|' '\n\n\n')

# Gerrit's equivalents of `gh pr create`: Chromium's `git cl upload`, Go's `git codereview mail`,
# git-review (Wikimedia, Qt, OpenStack), Android's `repo upload`, and a plain push to refs/for/<branch>.
GERRIT_RE="${GIT}[[:space:]]+(cl[[:space:]]+upload|codereview[[:space:]]+mail|review|push[[:space:]].*refs/for/[^[:space:]]*)|repo[[:space:]]+upload"
# git-review also downloads, lists, and compares changes; only its upload publishes anything,
# so each command is checked on its own: `git review -l; git review` still uploads.
GERRIT_READ_RE="${B}${GIT}[[:space:]]+review[[:space:]](.*[[:space:]])?(-[dxXNmls]|--(download|cherrypick|cherrypick-indicate|cherrypick-only|compare|list|setup))$E"
gerrit=""
printf '%s\n' "$commands" | grep -E "$B($GERRIT_RE)$E" | grep -q -v -E "$GERRIT_READ_RE" && gerrit=1

# gh pr create, gh issue create, and gh pr merge, as gh 2.108.0 reads them: flags can sit on either
# side of pr (gh pr -R o/r create), and new is another name for create. Until 2026-12-26 a flag
# there, or new, hid the command.
ARG=$'([^[:space:]"\']|"[^"]*"|\'[^\']*\'|[$][(][^)]*[)]|`[^`]*`)+'
FLAGS="([[:space:]]+-$ARG([[:space:]]+$ARG)?)*"
CREATE_PR="gh${FLAGS}[[:space:]]+pr${FLAGS}[[:space:]]+(create|new)"
CREATE_ISSUE="gh${FLAGS}[[:space:]]+issue${FLAGS}[[:space:]]+(create|new)"
MERGE_PR="gh${FLAGS}[[:space:]]+pr${FLAGS}[[:space:]]+merge"
runs() {  # runs <regex>: whether the command, its continued lines joined, runs something it matches
  local c=${cmd//$'\\\n'/ }
  printf '%s' "$c" | grep -q -E "$B($1)$E"
}

api_opens_pr() {  # a `gh api` POST to repos/<owner>/<repo>/pulls: gh POSTs for any field or --input unless -X GET
  case "$cmd" in *gh*api*pulls*) ;; *) return 1 ;; esac
  printf '%s\n' "$commands" | grep -o -E "${B}gh[[:space:]]+api[[:space:]].*" \
    | grep -E "repos/[^/[:space:]]+/[^/[:space:]]+/pulls$E" \
    | grep -v -i -E -- '(-X|--method)[[:space:]=]*GET' \
    | grep -q -i -E -- '(-X|--method)[[:space:]=]*POST|[[:space:]](-f|--(raw-)?field|--input)'
}

# A security report recon marked PRIVATE also blocks public issues and pushes. A command that
# opens a PR always reaches the PR's checks, whatever is chained around it: `git push && gh pr create`.
private_only="" merge="" pr=""
{ runs "$CREATE_PR" || api_opens_pr; } && pr=1
if [ -n "$gerrit" ]; then :
elif [ -z "$pr" ] && runs "$MERGE_PR"; then
  merge=1
elif runs "$CREATE_ISSUE|${GIT}[[:space:]]+push"; then
  private_only=1
elif [ -z "$pr" ]; then
  exit 0
fi
# Only a leading environment assignment skips: the same text in a PR body or a commit message doesn't.
skip_re='^[[:space:]]*([A-Za-z_][A-Za-z0-9_]*=[^[:space:]]*[[:space:]]+)*HOUSEGUEST_SKIP=1[[:space:]]'
skip=""; [[ $cmd =~ $skip_re ]] && skip=1

[ -n "$cwd" ] && { cd "$cwd" 2>/dev/null || true; }
# The command can run somewhere else than the session's directory: `cd <clone> && git push` from a
# session started outside the clone found no ledger and passed, until 2026-12-18. Follow each plain
# `cd` or `pushd` up to the first command this gate acts on, then each `git -C <dir>` on that command.
# A directory only a run could work out (`cd "$X"`) can't be followed, and leaves the gate where it was.
acts_re="$B(gh${FLAGS}[[:space:]]+(pr|issue|api)[[:space:]]|${GIT}[[:space:]]+push|$GERRIT_RE)"
unquote() { local d=${1//\"/}; d=${d//\'/}; printf '%s' "${d/#\~/$HOME}"; }
while IFS= read -r line; do
  if [[ $line =~ ^[[:space:]\(]*(cd|pushd)[[:space:]]+([^[:space:]\)]+)[[:space:]\)]*$ ]]; then
    cd "$(unquote "${BASH_REMATCH[2]}")" 2>/dev/null || true
  elif printf '%s' "$line" | grep -q -E "$acts_re"; then
    # Each -C is relative to the one before it, as git reads them.
    while IFS= read -r dir; do
      cd "$(unquote "$dir")" 2>/dev/null || true
    done < <(printf '%s' "$line" | grep -o -E "$GIT" | head -1 | grep -o -E -- "[[:space:]]-C[[:space:]]+$WORD" | sed -E 's/^[[:space:]]-C[[:space:]]+//')
    break
  fi
done <<< "$commands"
kind=""
if [ -n "$pr" ]; then kind="pr"
elif runs "$CREATE_ISSUE"; then kind="issue"; fi
gitdir=$(git rev-parse --git-dir 2>/dev/null)
[ -n "$gitdir$kind" ] || exit 0
ledger=""; [ -n "$gitdir" ] && ledger="$gitdir/houseguest/$(git branch --show-current)"
private() { [ -n "$ledger" ] && grep -q -E '^DECISION:[[:space:]]*PRIVATE' "$ledger/recon.md" 2>/dev/null; }

# A skip passes, and on a branch with a ledger it leaves a line in skipped.md naming what it
# skipped, so pr-copy's limits sentence can say which checks never ran. Before 2026-12-18 a skip
# left no trace, and a PR body could read as if every phase had held.
if [ -n "$skip" ]; then
  [ -n "$ledger" ] && [ -d "$ledger" ] || exit 0
  if [ -n "$merge" ]; then what="gh pr merge" open="merge.sh's checks"
  elif [ -n "$pr$gerrit" ]; then
    what="gh pr create"; [ -n "$gerrit" ] && what="Gerrit upload"
    open=$(bash "${CLAUDE_PLUGIN_ROOT:-$(dirname "$0")/..}/skills/oss-pr/scripts/next.sh" --all "$ledger" | paste -s -d ';' - | sed 's/;/; /g')
    [ -n "$open" ] || open="nothing open"
  else what="push or issue" open="the PRIVATE and title checks"
  fi
  printf '%s %s at %s skipped: %s\n' "$(date -u +%Y-%m-%dT%H:%M:%SZ)" "$what" "$(git rev-parse --short HEAD)" "$open" >> "$ledger/skipped.md"
  exit 0
fi

# Your own repos need no skip flag. Every repo the command names (-R, --repo, GH_REPO, or a gh api
# path) has to be yours, and so does the repo gh would target from this clone when a create or merge
# names none, or nothing does. Gerrit hosts never are. A recon that marked a security report PRIVATE
# still blocks.
if [ -z "$gerrit" ]; then
  room="${CLAUDE_PLUGIN_ROOT:-$(dirname "$0")/..}/skills/oss-pr/scripts/room.sh"
  # A title, a body, or a file being written can mention -R too, so that text comes out first. This
  # reads the few forms it knows (plain and quoted words, `<<'EOF'`, `"$(cat <<'EOF'`, commands that
  # can't run a file or turn one into arguments). On anything else it exits 1 and the whole command
  # is searched, text included. A repo found in the text only adds a check, which can block a PR to
  # your own repo: $unnamed, below, decides on its own whether the clone's default needs one too.
  named=$(printf '%s' "$cmd" | awk '
    { t = t $0 "\n" }
    function take() { got = substr(t, 1, RLENGTH); t = substr(t, RLENGTH + 1) }
    function heredoc(  at) {  # t starts at the newline before the text: remove it through its last line
      if (!(at = index(t, "\n" delim "\n"))) exit 1
      text = substr(t, 1, at); t = substr(t, at + length(delim) + 1); delim = ""
    }
    END {
      word = "^([A-Za-z0-9_./:=@%+,~^-]|[$][A-Za-z0-9_]|\047[^\047]*\047|\"([^\"\\\\`$]|\\\\.|[$][A-Za-z0-9_])*\")+"
      quoted_delim = "<<[ \t]*(\047[A-Za-z0-9_]+\047|\"[A-Za-z0-9_]+\")"
      while (t != "") {
        if (match(t, /^[ \t]([ \t]|\\\n)*/)) { take(); kept = kept " " }
        else if (match(t, /^[0-9]*>&[0-9][ \t\n;&|]/)) { RLENGTH--; take(); kept = kept got }
        else if (match(t, /^[0-9]*>>?/)) { take(); kept = kept got; to_file = 1 }
        else if (match(t, "^" quoted_delim)) {
          take(); if (delim != "" || t !~ /^[ \t\n;&|>]/) exit 1
          delim = got; gsub(/[^A-Za-z0-9_]/, "", delim)
        } else if (is_text && match(t, "^\"[$]\\(cat " quoted_delim "\n")) {
          take(); delim = got; sub(/^[^<]*/, "", delim); gsub(/[^A-Za-z0-9_]/, "", delim)
          t = "\n" t; heredoc()
          if (!match(t, /^\n[ \t]*\)"[ \t\n;&|>]/)) exit 1
          RLENGTH--; take(); is_text = 0
        } else if (match(t, /^[\n;&|]/)) {
          if (substr(t, 1, 1) == "\n" && delim != "") {
            heredoc()
            # A script being written can name the repo its own `gh pr create` goes to.
            if (text ~ /gh[ \t\n\\]+(-[^;&|]*[ \t\n\\])?((pr|issue)[ \t\n\\]+(-[^;&|]*[ \t\n\\])?(create|new|merge)|api)/) exit 1
            match(t, /^\n/)
          }
          take(); kept = kept got; n = is_text = to_file = creates = 0
        } else if (match(t, word)) {
          take()
          if (is_text) { is_text = 0; continue }
          if (creates && got ~ /^--(title|body)=/) continue
          kept = kept got
          if (to_file) { to_file = 0; continue }
          if (n == 0 && got ~ /^[A-Za-z_][A-Za-z0-9_]*=/) continue
          said = n++ ? said " " got : got
          if (n == 1 && got !~ /^(cat|cd|echo|gh|git|head|mkdir|tail)$/) exit 1
          if (n == 2 && said ~ /^(gh|git) / && said !~ /^(gh (api|issue|pr)|git (add|commit|push))$/) exit 1
          if (n == 3) creates = said ~ /^gh (issue|pr) create$/
          is_text = creates && got ~ /^(-t|--title|-b|--body)$/
        } else exit 1
      }
      printf "%s", kept
    }') || named=$cmd
  named=${named//$'\\\n'/ }
  # The value can be glued on (-Ro/r), and -R can end a cluster of the flags that take no value (-dR o/r).
  repo_re='[^-[:space:];&|)][^[:space:];&|)]*'
  flag_re="(-R|--repo)[[:space:]=]+$repo_re|(^|[^A-Za-z0-9_-])-[defw]*R[[:space:]=]*$repo_re"
  targets=$(printf '%s' "$named" | tr '\n' ' ' | grep -o -E -- "$flag_re|GH_REPO=$repo_re|repos/[^/[:space:]]+/[^/[:space:]]+/pulls" \
    | sed -E 's/^[^A-Za-z0-9_-]?(-[defw]*R|--repo)[[:space:]=]*//; s/^GH_REPO=//; s#^repos/##; s#/pulls$##' | tr -d "\"'" \
    | sed -E 's#^(https?://)?github\.com/##; s#^\{owner\}/\{repo\}$#.#')
  # One create or merge per line, with GH_REPO=o/r in front of it rewritten as its -R. A line that names
  # no repo goes to the default, whatever the other lines name. Quoted text that wasn't taken out can
  # split a command from its -R, which only checks the default as well.
  acts="$CREATE_PR|$CREATE_ISSUE|$MERGE_PR"
  # A -R counts only as a word of its own, never inside quoted text: each line loses its words and
  # redirects from the left until a repo flag comes first. A word this can't read (nested quoting, a
  # comment, the end of a $(...)) stops it there, and the default is checked. Still missed, since
  # nobody writes them: another flag's value that is a -R (--label -Ro/r), and a later -R "".
  simple=$'[^\\"\'`$()#]|[$][A-Za-z0-9_]|\'[^\']*\'|"([^\\"`$]|[$][A-Za-z0-9_])*"'
  word=$'([A-Za-z0-9_./:=@%+,~^-]|[$][A-Za-z0-9_]|\'[^\']*\'|"([^\\"`$]|\\\\.|[$][A-Za-z0-9_]|[$][(]('"$simple"$')*[)])*")+'
  unnamed=$(printf '%s' "$named" | tr ';&|' '\n\n\n' \
    | sed -E -e "s/([R[:space:]=])(\"\"|'')/\\1-/g" -e "s#(^|[^A-Za-z0-9_])GH_REPO=($repo_re)[[:space:]]+gh[[:space:]]#\\1gh -R \\2 #g" \
      -e "s#$B($acts)#\\1\\"$'\n'"\\2#g" \
    | grep -E "^($acts)$E" \
    | sed -E -e :a -e "/^gh[[:space:]]+(--repo[[:space:]=]+|-[defw]*R[[:space:]=]*)$repo_re/d" \
      -e "s!^gh[[:space:]]+([0-9]*>>?[[:space:]]*)?$word!gh!" -e ta)
  [ -z "$unnamed" ] || targets="$targets ."
  own=1
  for t in ${targets:-.}; do
    if [ "$t" = . ]; then out=$(bash "$room" --quick); else out=$(bash "$room" --quick --repo "$t"); fi
    case "$out" in "ROOM: own"*) ;; *) own=""; break ;; esac
  done
  [ -n "$own" ] && ! private && exit 0

  # What happens to it on arrival. A PRIVATE recon has its own block below, which comes first.
  target=$(printf '%s' "$out" | sed -n -E 's/^ROOM: [a-z]+ \(([^/[:space:]:]+\/[^/[:space:]:]+): .*/\1/p')
  if [ -n "$kind" ] && [ -n "$target" ] && ! private && ! { [ -n "$ledger" ] && [ -s "$ledger/arrival-ack.md" ]; }; then
    if ! report=$(bash "${CLAUDE_PLUGIN_ROOT:-$(dirname "$0")/..}/skills/oss-pr/scripts/arrival.sh" --repo "$target" --kind "$kind" 2>&1); then
      noun="PR"; [ "$kind" = issue ] && noun=issue
      cat >&2 <<EOF
houseguest stopped this $noun before it opened on $target. Show the user what's below, quoted, and
ask what they want to do ("What happens on arrival" in references/recon.md has the options).

$report

Once they've decided: with a ledger, write their answer to ${ledger:-<ledger>}/arrival-ack.md and rerun.
Without one, rerun the same command prefixed with HOUSEGUEST_SKIP=1.
EOF
      exit 2
    fi
  fi
fi
[ -n "$gitdir" ] || exit 0

cmd_title() {  # cmd_title <ledger title file>: the file's first line when the command reads it, else the command's --title
  # The file comes first: in `--title "$(cat .../pr-title.txt)"` the quoted text is the `$(cat ...)` itself.
  if [ -f "$1" ] && printf '%s' "$cmd" | grep -q "$(basename "$1")"; then head -1 "$1"; return; fi
  printf '%s' "$cmd" | sed -n -E "s/.*(--title|-t)[ =]+\"([^\"]*)\".*/\2/p; s/.*(--title|-t)[ =]+'([^']*)'.*/\2/p" | head -1
}
title_flags() {  # title_flags <stats file> <title>: what title.sh flags, joined by ";", or nothing when it passes
  local out
  out=$(bash "${CLAUDE_PLUGIN_ROOT:-$(dirname "$0")/..}/skills/oss-pr/scripts/title.sh" --stats "$1" "$2" 2>/dev/null) && return 0
  out=$(echo "$out" | sed -n '/^FLAG/,$p' | grep '^  - ' | sed 's/^  - //' | tr '\n' ';' | sed 's/;$//' | cut -c1-240)
  [ -n "$out" ] || out="title.sh couldn't read $1"
  printf '%s' "$out"
}

if [ -n "$merge" ]; then
  # Only PRs houseguest made: the PR's head branch has a ledger in this clone.
  # Flags from before merge go in front of the ones after it: \1 is gh's, \6 is pr's (FLAGS holds 4 groups).
  args=${cmd//$'\\\n'/ }
  args=$(printf '%s' "$args" | tr '\n' ' ' | sed -E -e "s/.*gh($FLAGS)[[:space:]]+pr($FLAGS)[[:space:]]+merge/\\1\\6/" -e 's/[;&|)`].*//')
  # The PR is the first word that's neither a flag nor a flag's value, wherever it sits.
  sel=$(printf '%s' "$args" | sed -E -e ':a' -e "s/^[[:space:]]+(-[RAbFt]|--(repo|author-email|body|body-file|subject|match-head-commit))([[:space:]]+|=)(\"[^\"]*\"|'[^']*'|[^[:space:]]+)//" -e ta \
    -e 's/^[[:space:]]+-[^[:space:]]*//' -e ta -e 's/^[[:space:]]+//; s/[[:space:]].*//' | tr -d "\"'")
  repo=$(printf '%s' "$args" | sed -n -E 's/.*(-R|--repo)[ =]+([^[:space:]]+).*/\2/p' | tr -d "\"'")
  head=$(gh pr view ${sel:+"$sel"} ${repo:+-R "$repo"} --json headRefName -q .headRefName 2>/dev/null)
  ledger="$(git rev-parse --git-dir)/houseguest/$head"
  [ -n "$head" ] && [ -d "$ledger" ] || exit 0
  if printf '%s' "$args" | grep -q -E "(^|[[:space:]])--auto(=|$E)"; then
    why="--auto merges whenever checks go green, so a comment that lands after this runs gets no answer before the merge. Run merge.sh, answer what it lists, and merge by hand"
  else
    method=""
    printf '%s' "$args" | grep -q -E "(^|[[:space:]])(-s|--squash)$E" && method=--squash
    printf '%s' "$args" | grep -q -E "(^|[[:space:]])(-m|--merge)$E" && method=--merge
    printf '%s' "$args" | grep -q -E "(^|[[:space:]])(-r|--rebase)$E" && method=--rebase
    out=$(bash "${CLAUDE_PLUGIN_ROOT:-$(dirname "$0")/..}/skills/oss-pr/scripts/merge.sh" ${sel:+"$sel"} ${repo:+-R "$repo"} $method --ledger "$ledger" 2>&1) && exit 0
    why="merge.sh says it isn't ready:
$out"
  fi
  cat >&2 <<EOF
houseguest blocked this merge. $why

Answer each open comment ("When you merge it yourself" in the oss-pr skill), then rerun merge.sh.
If the user explicitly says to merge anyway, rerun the same command prefixed with HOUSEGUEST_SKIP=1.
EOF
  exit 2
fi

# A push chained in front of opening a PR goes on to the PR's checks, unless recon said PRIVATE.
[ -n "$pr" ] && ! grep -q -E '^DECISION:[[:space:]]*PRIVATE' "$(git rev-parse --git-dir)/houseguest/$(git branch --show-current)/recon.md" 2>/dev/null && private_only=""
if [ -n "$private_only" ]; then
  ledger="$(git rev-parse --git-dir)/houseguest/$(git branch --show-current)"
  if ! grep -q -E '^DECISION:[[:space:]]*PRIVATE' "$ledger/recon.md" 2>/dev/null; then
    # An issue filed from a branch houseguest keeps a ledger for gets the same title check as a PR,
    # against the titles of issues this repo's maintainers closed as completed.
    runs "$CREATE_ISSUE" && [ -d "$ledger" ] || exit 0
    ttl=$(cmd_title "$ledger/issue-title.txt") why=""
    [ -n "$ttl" ] || exit 0
    if [ ! -f "$ledger/issue-titles.json" ]; then
      why="the title isn't checked: run title.sh --issues --save \"$ledger/issue-titles.json\" first (see pr-copy.md)"
    elif [ ! -s "$ledger/title-ack.md" ]; then
      tf=$(title_flags "$ledger/issue-titles.json" "$ttl")
      [ -n "$tf" ] && why="the title doesn't match the titles of issues this repo's maintainers acted on: $tf. Rewrite it, or explain in title-ack.md why it's right"
    fi
    [ -z "$why" ] && exit 0
    cat >&2 <<EOF
houseguest blocked this issue: $why.
If the user explicitly says to skip the check, rerun the same command prefixed with HOUSEGUEST_SKIP=1.
EOF
    exit 2
  fi
  # The advisory's temporary private fork (<repo>-ghsa-xxxx-xxxx-xxxx) is where the fix belongs.
  for w in $(printf '%s' "$cmd" | sed -E "s/.*${GIT}[[:space:]]+push//"); do
    case "$w" in -*) continue ;; esac
    url=$(git remote get-url "$w" 2>/dev/null || printf '%s' "$w")
    printf '%s' "$url" | grep -q -E -- '-ghsa(-[a-z0-9]{4}){3}' && exit 0
  done
  cat >&2 <<EOF
houseguest blocked this: recon.md says this is a security vulnerability (DECISION: PRIVATE).
Nothing about it goes public until the maintainers publish an advisory: report it through the
channel in SECURITY.md, and push a fix only to the advisory's private fork (its name ends in
-ghsa-...). If the user explicitly says to go ahead, rerun the command prefixed with HOUSEGUEST_SKIP=1.
EOF
  exit 2
fi

branch=$(git branch --show-current)
ledger="$(git rev-parse --git-dir)/houseguest/$branch"

# Only gate contributions upstream: a fork, or a clone with an `upstream` remote. Gerrit has
# no forks, so there it's a project that checks in its review setup, any `repo upload` (Android's
# projects check in none), or a branch oss-pr already keeps a ledger for.
if [ -n "$gerrit" ]; then
  top=$(git rev-parse --show-toplevel)
  [ -e "$top/codereview.settings" ] || [ -e "$top/codereview.cfg" ] || [ -e "$top/.gitreview" ] || [ -d "$ledger" ] \
    || printf '%s' "$cmd" | grep -q -E "${B}repo[[:space:]]+upload$E" || exit 0
elif ! git remote get-url upstream >/dev/null 2>&1; then
  [ "$(gh repo view --json isFork -q .isFork 2>/dev/null)" = "true" ] || exit 0
fi
problems=""
add() { problems="${problems}  - $1
"; }
# Every phase's condition lives in next.sh, which the session also runs between phases.
while IFS= read -r why; do
  [ -n "$why" ] && add "$why"
done < <(bash "${CLAUDE_PLUGIN_ROOT:-$(dirname "$0")/..}/skills/oss-pr/scripts/next.sh" --all "$ledger")

# The title, when one is passed: recheck it against the repo's title conventions. On Gerrit
# the title is the commit's subject (`git cl upload -t` titles the patchset, not the change),
# and it's checked only when title.sh found merged titles to learn from.
if [ -n "$gerrit" ]; then
  ttl=""; [ -f "$ledger/titles.json" ] && ttl=$(git log -1 --format=%s)
else
  ttl=$(cmd_title "$ledger/pr-title.txt")
fi
if [ -n "$ttl" ] && [ -f "$ledger/titles.json" ] && [ ! -s "$ledger/title-ack.md" ]; then
  tf=$(title_flags "$ledger/titles.json" "$ttl")
  [ -n "$tf" ] && add "title doesn't match the repo's title conventions: $tf. Rewrite it, or explain in title-ack.md why it's right"
elif [ -n "$ttl" ] && [ ! -f "$ledger/titles.json" ]; then
  add "title not checked: run title.sh --save \"$ledger/titles.json\" first (see pr-copy.md)"
fi

[ -z "$problems" ] && exit 0

what="PR"; [ -n "$gerrit" ] && what="Gerrit change"
cat >&2 <<EOF
houseguest blocked this $what. The oss-pr ledger at $ledger isn't complete:
$problems
Finish the missing phases with the oss-pr skill. If the user explicitly says to skip
the checks for this $what, first add each item above to the limits sentence in pr-body.md,
then rerun the same command prefixed with HOUSEGUEST_SKIP=1. The skip is logged in skipped.md.
EOF
exit 2
