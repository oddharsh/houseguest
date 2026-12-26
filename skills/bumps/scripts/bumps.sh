#!/usr/bin/env bash
# What did a dependency ship since you last read its release notes, and which of it touches this repo?
#
#   bumps.sh                                     each row of .github/upstreams.json: read, latest, unread
#   bumps.sh NAME                                that row's notes after the version last read
#   bumps.sh OWNER/REPO FROM TO [--tag PREFIX]   any GitHub repo's notes after FROM, through TO
#
# Run it from the repo that has the dependency. A row is {name, repo, tag, read}: tag is what the
# release tags put before the number (oxlint_v), and read is the last version somebody briefed.
#
# Notes print oldest release first, every line kept, each with a mark that says where to read first:
#   BREAK    breaking, removed, renamed, deprecated, no longer, rejects
#   DEFAULT  mentions a default
#   NEW      adds or supports something, or names a --flag
# The marks are word matches, so the reader still judges every line. After each release, a HERE
# line names a backticked term from its notes that this repo's tracked files also contain, rarest
# first, with up to 3 of the files. Plain words and terms in over 30 files are left out, so no HERE
# line doesn't mean no effect. Prereleases are left out too.
# Reads only, from GitHub. Needs gh, git, and jq.
# Exits 2 on a bad argument, or when FROM isn't one of the repo's releases (a typo would otherwise
# read as "nothing new"), and 3 when a lookup failed.

set -uo pipefail
tag="" args=()
while [ $# -gt 0 ]; do
  case "$1" in
    --tag) [ $# -gt 1 ] || { echo "bumps.sh: --tag takes a prefix, like v" >&2; exit 2; }; tag="$2"; shift 2 ;;
    -h|--help) sed -n '2,21p' "$0"; exit 0 ;;
    -*) echo "bumps.sh: unknown argument $1" >&2; exit 2 ;;
    *) args+=("$1"); shift ;;
  esac
done
root=$(git rev-parse --show-toplevel 2>/dev/null) || { echo "bumps.sh: run it inside a git repo" >&2; exit 2; }
rows="$root/.github/upstreams.json"
W=$(mktemp -d); trap 'rm -rf "$W"' EXIT

# releases REPO TAG FROM: that repo's releases newer than FROM into $W/new, oldest first, one JSON
# object per line. Returns 2 when FROM isn't a release and 3 when a lookup failed. It reads every
# page, since a backport can publish FROM after the major that follows it.
releases() {
  local page=1 count
  : > "$W/all"
  while :; do
    if [ "$page" -gt 20 ]; then echo "bumps.sh: $1 has over 2000 releases, more than this reads" >&2; return 3; fi
    gh api "repos/$1/releases?per_page=100&page=$page" > "$W/page" 2> "$W/err" \
      || { echo "bumps.sh: couldn't read $1's releases: $(head -1 "$W/err")" >&2; return 3; }
    count=$(jq length "$W/page") || return 3
    cat "$W/page" >> "$W/all"
    [ "$count" -lt 100 ] && break
    page=$((page + 1))
  done
  jq -s -c --arg tag "$2" --arg from "$3" '
    def parts: split(".") | map(tonumber);
    [ .[][] | select((.draft or .prerelease) | not) | select(.tag_name | startswith($tag))
      | .version = .tag_name[($tag | length):] | select(.version | test("^[0-9]+([.][0-9]+)*$"))
      | {version, date: .published_at[:10], body: (.body // "")} ]
    | if any(.[]; .version == $from) then . else halt_error(5) end
    | map(select((.version | parts) > ($from | parts))) | sort_by(.version | parts) | .[]' \
    "$W/all" > "$W/new" 2> "$W/err" && return 0
  # jq exits 5 for the halt above and for a crash; only the halt prints the release list.
  if [ "$(head -c 1 "$W/err")" = "[" ]; then
    echo "bumps.sh: $1 has no release tagged $2$3; check the version and the tag prefix" >&2; return 2
  fi
  echo "bumps.sh: couldn't parse $1's releases: $(head -1 "$W/err")" >&2; return 3
}

row() { jq -r --arg name "$1" '.[] | select(.name == $name) | [.repo, .tag, .read] | join("\u001f")' "$rows"; }

if [ ${#args[@]} -eq 0 ]; then
  [ -f "$rows" ] || { echo "bumps.sh: no .github/upstreams.json here; name a repo: bumps.sh OWNER/REPO FROM TO" >&2; exit 2; }
  names=$(jq -r '.[].name' "$rows") || exit 2
  status=0 behind=0 unread=0
  printf '%-22s %-10s %-10s %s\n' DEPENDENCY READ LATEST UNREAD
  while IFS= read -r name; do
    IFS=$'\037' read -r repo tag from <<< "$(row "$name")"
    releases "$repo" "$tag" "$from"; rc=$?
    if [ "$rc" -ne 0 ]; then
      printf '%-22s %-10s %-10s %s\n' "$name" "$from" UNKNOWN UNKNOWN
      [ "$rc" -gt "$status" ] && status=$rc
      continue
    fi
    n=$(wc -l < "$W/new" | tr -d ' ')
    latest=$(tail -1 "$W/new" | jq -r .version)
    printf '%-22s %-10s %-10s %s\n' "$name" "$from" "${latest:-$from}" "$n"
    [ "$n" -gt 0 ] && behind=$((behind + 1)) unread=$((unread + n))
  done <<< "$names"
  echo "UNREAD: $unread releases across $behind dependencies"
  exit "$status"
fi

to=""
case ${#args[@]} in
  1) [ -f "$rows" ] || { echo "bumps.sh: no .github/upstreams.json here" >&2; exit 2; }
     name="${args[0]}"
     found=$(row "$name")
     [ -n "$found" ] || { echo "bumps.sh: no row named $name in .github/upstreams.json" >&2; exit 2; }
     IFS=$'\037' read -r repo tag from <<< "$found" ;;
  3) repo="${args[0]}" name="${args[0]}" from="${args[1]}" to="${args[2]}" ;;
  *) echo "bumps.sh: takes no name, one NAME, or OWNER/REPO FROM TO" >&2; exit 2 ;;
esac
releases "$repo" "$tag" "$from" || exit $?
if [ -n "$to" ]; then
  jq -s -e --arg to "$to" 'any(.[]; .version == $to)' "$W/new" > /dev/null \
    || { echo "bumps.sh: $repo has no release tagged $tag$to after $tag$from" >&2; exit 2; }
fi

breaking='(^|[^[:alnum:]_])(breaking|no longer|remov(e|es|ed|al)|renam(e|es|ed)|deprecat(e|es|ed|ion)|rejects?)($|[^[:alnum:]_])'
new='(^|[^[:alnum:]_])(add(s|ed)?|supports?|introduc(e|es|ed)|implements?|allows?|new)($|[^[:alnum:]_])|(^|[^[:alnum:]-])--[a-z]'
count=0
while IFS= read -r release; do
  version=$(jq -r .version <<< "$release")
  jq -r .body <<< "$release" | tr -d '\r' > "$W/body"
  count=$((count + 1))
  printf '== %s %s %s\n' "$name" "$version" "$(jq -r .date <<< "$release")"
  while IFS= read -r line; do
    [ -n "${line//[[:space:]]/}" ] || continue
    mark=-
    if grep -qiE "$breaking" <<< "$line"; then mark=BREAK
    elif grep -qi 'default' <<< "$line"; then mark=DEFAULT
    elif grep -qiE -e "$new" <<< "$line"; then mark=NEW; fi
    printf '%-8s%s\n' "$mark" "$line"
  done < "$W/body"
  # Plain words (`path`, `Read`) match everywhere, so a term needs a digit, a symbol, a space, or
  # inner capitals. Past briefs quote the notes, so they don't count as a use.
  grep -oE '`[^`]+`' "$W/body" | tr -d '`' | grep -E '[A-Za-z]' | grep -E '.{3}' \
    | grep -vE '^[A-Za-z]?[a-z]+$' | sort -u > "$W/terms"
  if [ -s "$W/terms" ]; then
    # Shallow paths first, since fixtures and saved output tend to sit deepest.
    git -C "$root" grep -n -o -w -I -F -f "$W/terms" -- ':(exclude)*bumps/*' ':(exclude).github/upstreams.json' \
      | awk -F: '{ print split($1, _, "/") "\t" $0 }' | sort -s -n -k1,1 | cut -f2- > "$W/hits"
    awk -F: -v most=30 '
      { place = $1 ":" $2; term = substr($0, length(place) + 2)
        if (!((term, $1) in seen)) { seen[term, $1] = 1; files[term]++; if (files[term] <= 3) list[term] = list[term] " " place } }
      END { for (term in files) if (files[term] <= most)
              printf "%d\tHERE    `%s` in %d file%s:%s\n", files[term], term, files[term], (files[term] == 1 ? "" : "s"), list[term] }' \
      "$W/hits" | sort -n | cut -f2-
  fi
  echo
  [ "$version" = "$to" ] && break
done < "$W/new"
echo "RELEASES: $count AFTER: $from"
