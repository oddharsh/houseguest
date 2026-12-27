#!/usr/bin/env bash
# Score agents/maintainer-review.md against past PRs whose outcome we know.
#
#   run.sh prep   <out-dir> [corpus.jsonl...]   rebuild each PR offline
#   run.sh review <out-dir> [--model M] [--jobs N]
#   run.sh verify <out-dir> [--model M] [--jobs N]
#   run.sh judge  <out-dir> [--model M] [--jobs N]
#   run.sh score  <out-dir>
#   run.sh checkeval <out-dir> [findings.jsonl] [--model M] [--jobs N] [--runs N]
#   run.sh checkeval-score <out-dir> [findings.jsonl]  rescore saved verdicts
#   run.sh all    <out-dir> [--model M] [--jobs N]
#   run.sh archive <out-dir> <dest-dir>         copy cases and scores, not clones
#
# Corpora default to recall.jsonl and noise.jsonl beside this script. A row
# may name `head`, the commit the maintainer reviewed, and `as_of`, when they
# said it, for a PR whose final head already carries the fix they asked for (or
# lost its commits); prep then builds that commit and uses the body as it stood
# at `as_of`. Each
# stage skips cases whose output already exists, so a rerun after a prompt
# change only needs `rm <out-dir>/*/{review.md,checks.json} <out-dir>/keys/*/judge.json`
# first.
#
# The answer key stays out of the case directory, which the reviewer and the
# finding check can read: <out-dir>/keys/<case>/ holds case.json (the set, the
# maintainer's reason and quote, the prompt hash), judge-prompt.md, and
# judge.json. On 2026-11-09 all 23 reviewers opened a case.json left beside
# the repo before reviewing.
#
# prep: for each PR, a fresh git repo at the merge base (50 commits of history,
#   no remote), with the PR's final tree as one commit on top, plus the body,
#   the diff, and policy.sh's view of CONTRIBUTING and the AI policy as of the
#   moment the PR opened. Nothing the reviewer gets was written after that.
# review: the agent body as the system prompt, prompt.md as the task, run with
#   `claude -p` in the case's repo. No WebFetch and no gh or curl: a reviewer
#   that can reach GitHub can read how the PR ended.
# verify: list the review's Important findings, then run agents/finding-check.md
#   on each one alone, in the case's repo and as offline as the review. The
#   verdicts go in checks.json; the judge drops what they refute, as the skill
#   keeps a refuted finding from starting a round. A finding the reviewer tagged
#   Basis: argued gets no check and an ARGUED row, which the judge grades a nit,
#   as the skill sends it to the user.
# judge: a second model splits the review into findings, marks each blocking or
#   nit, and for the recall set says whether one names the maintainer's reason.
# checkeval: score agents/finding-check.md alone, on findings whose truth is
#   known (findings.jsonl): true ones a maintainer or GitHub bore out, and false
#   ones, real or planted, each aimed at one step of the check. Preps any case a
#   finding needs from recall.jsonl or noise.jsonl, runs the same check verify
#   runs, --runs times per finding, and scores whether each verdict decides the
#   finding's fate right: a true finding must come back CONFIRMED to start a
#   round, and a false or pre-existing one must not. Verdicts go in
#   <out-dir>/checkeval/, outside every case directory; the truth stays in the
#   corpus, which the checker never gets.
#   On 2026-12-07 the CLI's default model returned a 404; pass --model.
# score: recall (hits / recall cases) and noise (clean PRs with a blocking
#   finding, and blocking findings per clean PR), then hits, clean-PR blocking
#   findings, and nits on every PR, each split by the Basis the reviewer tagged
#   (run, read, argued; none for an untagged review), as a table and
#   scores.json.
#
# review, verify, and judge need a logged-in `claude` CLI (`claude auth
# status`). A session that can't run one can do those steps itself: write
# review.md from prompt.md and system.md; checks.json as {checker_prompt,
# checks: [{finding, verdict, evidence}]} from agents/finding-check.md, one
# check per Important finding, in each case directory; and judge.json from
# judge-prompt.md and judge.md, in keys/<case>/. Whoever writes review.md and
# checks.json must not read keys/. score doesn't care who wrote them.
#
# Every `claude` call passes --strict-mcp-config, --disable-slash-commands, and
# --setting-sources project, so it sees only the case and its prompts. Without
# them each call also loaded the runner's own MCP servers, skills, and global
# CLAUDE.md: 345,523 context tokens before the prompt, against 2,689 with them
# (one "reply ok" call each, 2026-12-09). --bare would do the same, but it
# needs an API key and skips a claude.ai login.

set -uo pipefail
here=$(cd "$(dirname "$0")" && pwd)
plugin=$(cd "$here/../.." && pwd)
cmd="${1:?usage: run.sh <prep|review|verify|judge|score|all|archive> <out-dir> ...}"
out="${2:?usage: run.sh $cmd <out-dir> ...}"
shift 2
model="" jobs=4 runs=1 corpora=()
while [ $# -gt 0 ]; do
  case "$1" in
    --model) model="$2"; shift 2 ;;
    --jobs) jobs="$2"; shift 2 ;;
    --runs) runs="$2"; shift 2 ;;
    *) corpora+=("$1"); shift ;;
  esac
done
findings="${corpora[0]:-$here/findings.jsonl}"
[ ${#corpora[@]} -eq 0 ] && corpora=("$here/recall.jsonl" "$here/noise.jsonl")
mkdir -p "$out"; out=$(cd "$out" && pwd)

# --- prep ---------------------------------------------------------------------
# The reviewer prompt under test, frontmatter stripped, into system.md; prints its
# hash, which goes in case.json so scores from different prompt versions don't
# get mixed up.
key() { echo "$out/keys/${1##*/}"; }  # key <case dir>: where its answer key lives
case_dir() {  # case_dir <PR url>: where prep puts that PR
  local repo; repo=$(sed -E 's#https://github.com/([^/]+/[^/]+)/pull/.*#\1#' <<<"$1")
  echo "$out/$(tr / _ <<<"$repo")_${1##*/}"
}
system_prompt() {  # system_prompt <case dir>
  awk 'f >= 2; /^---$/ { f++ }' "$plugin/agents/maintainer-review.md" > "$1/system.md"
  git hash-object "$1/system.md" | cut -c1-12
}

prep_one() {  # prep_one <set> <json row>
  local set="$1" row="$2" url repo n dir
  url=$(jq -r .url <<<"$row")
  repo=$(sed -E 's#https://github.com/([^/]+/[^/]+)/pull/.*#\1#' <<<"$url")
  n=${url##*/}
  dir=$(case_dir "$url")
  local k; k=$(key "$dir")
  if [ -f "$dir/prompt.md" ]; then
    # A case prepped before the key moved out still has it beside the repo.
    mkdir -p "$k"; mv "$dir"/{case.json,judge-prompt.md,judge.json} "$k/" 2>/dev/null
    # A cached case still gets today's prompt, or a rerun after a prompt change replays the old one.
    jq --arg p "$(system_prompt "$dir")" '.reviewer_prompt = $p' "$k/case.json" > "$k/case.json.new" \
      && mv "$k/case.json.new" "$k/case.json"
    echo "prep: $repo#$n (cached)"; return
  fi
  rm -rf "$dir" "$k"; mkdir -p "$dir" "$k"

  local pr base head created mb
  pr=$(gh api "repos/$repo/pulls/$n") || { echo "prep: $repo#$n: PR lookup failed" >&2; return 1; }
  base=$(jq -r .base.sha <<<"$pr"); created=$(jq -r .created_at <<<"$pr")
  head=$(jq -r '.head // empty' <<<"$row"); [ -z "$head" ] && head=$(jq -r .head.sha <<<"$pr")
  local as_of; as_of=$(jq -r '.as_of // empty' <<<"$row")
  # The merge base, not the base tip: it's what GitHub diffs a PR against.
  mb=$(gh api "repos/$repo/compare/$base...$head" --jq .merge_base_commit.sha 2>/dev/null)
  [ -z "$mb" ] && mb="$base"

  local ws="$dir/repo" login
  login=$(jq -r .user.login <<<"$pr")
  g() { git -C "$ws" -c commit.gpgsign=false -c user.name="$login" -c user.email="$login@users.noreply.github.com" "$@"; }
  git init -q "$ws"
  g remote add origin "https://github.com/$repo"
  { g fetch -q --depth=50 origin "$mb" \
    && { g fetch -q --depth=1 origin "$head" 2>/dev/null || g fetch -q --depth=1 origin "refs/pull/$n/head"; } \
    && g checkout -q --detach "$mb" \
    && g update-ref refs/tags/base "$mb" \
    && g checkout -q -b pr \
    && g read-tree -u --reset "$head" \
    && g commit -q --allow-empty -m "$(g log -1 --format=%B "$head")"; } \
    || { echo "prep: $repo#$n: couldn't rebuild the PR" >&2; rm -rf "$dir" "$k"; return 1; }
  # HEAD is now one commit holding the PR's final tree, with the head commit's
  # message, so the reviewer sees what the contributor wrote and none of the
  # PR's later history. Without the remote it can't fetch what came after.
  g remote remove origin
  rm -f "$ws/.git/FETCH_HEAD"

  g diff base...HEAD > "$dir/diff.patch"
  # Maintainers retitle PRs they close ("AI junk", "[rejected AI] ..."), which
  # hands the reviewer the verdict. Use the title the PR opened with. Body edits
  # are rarer; ones by anyone but the author get flagged in case.json.
  local title edits
  title=$(gh api graphql -F n="$n" -f o="${repo%/*}" -f r="${repo#*/}" -f query='
    query($o:String!,$r:String!,$n:Int!){repository(owner:$o,name:$r){pullRequest(number:$n){
      timelineItems(itemTypes:[RENAMED_TITLE_EVENT],first:1){nodes{... on RenamedTitleEvent{previousTitle}}}
      userContentEdits(first:20){nodes{editor{login} editedAt diff}}}}}' 2>/dev/null \
    | jq -c --arg t "$as_of" '.data.repository.pullRequest | [.timelineItems.nodes[0].previousTitle // null,
      ([.userContentEdits.nodes[] | select($t == "" or .editedAt <= $t) | .editor.login | select(. != null)] | unique),
      ([.userContentEdits.nodes[] | select($t != "" and .editedAt <= $t)] | max_by(.editedAt) | .diff // null)]' 2>/dev/null)
  edits=$(jq -c --arg a "$login" '.[1] - [$a]' <<<"${title:-[null,[],null]}")
  local body; body=$(jq -r '.[2] // empty' <<<"${title:-[null,[],null]}")
  title=$(jq -r '.[0] // empty' <<<"${title:-[null,[],null]}")
  [ -z "$title" ] && title=$(jq -r .title <<<"$pr")
  [ -z "$body" ] && body=$(jq -r '.body // ""' <<<"$pr")
  { echo "# $title"; echo; echo "$body"; } > "$dir/pr-body.md"
  bash "$plugin/skills/oss-pr/scripts/policy.sh" --repo "$repo" --as-of "$created" --keep "$dir/docs" \
    > "$dir/policy.md" 2>/dev/null

  jq -n --arg set "$set" --arg repo "$repo" --argjson n "$n" --arg url "$url" --arg mb "$mb" \
    --arg head "$head" --arg created "$created" --argjson row "$row" \
    --arg prompt "$(system_prompt "$dir")" --arg title "$title" \
    --argjson edits "${edits:-[]}" \
    '{set: $set, repo: $repo, number: $n, url: $url, merge_base: $mb, head: $head, created: $created,
      title: $title, body_edited_by_others: $edits, reviewer_prompt: $prompt} + $row' > "$k/case.json"
  cat > "$dir/prompt.md" <<EOF
Review this pull request to $repo.

- The repo: \`$ws\`, a clone at the PR's base with the PR applied. HEAD is the PR; the tag \`base\` is the base it branched from. The diff is \`git diff base...HEAD\`, also saved at \`$dir/diff.patch\`.
- The drafted body: \`$dir/pr-body.md\` (title on the first line).
- CONTRIBUTING and any AI policy: read them in the repo, and \`$dir/policy.md\` lists every contribution and AI policy source as of the moment the PR opened, with copies under \`$dir/docs\`.
- The ledger: none. This PR wasn't drafted with houseguest, so there's no intent.md, recon.md, or proof. Judge the claims in the body against the code and the repo.
- The lean ladder: \`$plugin/skills/oss-pr/references/lean.md\`.

This review runs offline, on a PR from the past. Don't use the network: no WebFetch, gh, curl, or git fetch. Anything on GitHub from after the PR opened would tell you how it ended.
EOF
  echo "prep: $repo#$n ($set) at ${mb:0:10}"
}

prep() {
  local c set
  for c in "${corpora[@]}"; do
    case "$(basename "$c")" in recall*) set=recall ;; noise*) set=noise ;; *) set=$(basename "$c" .jsonl) ;; esac
    while IFS= read -r row; do
      [ -z "$row" ] && continue
      prep_one "$set" "$row"
    done < "$c"
  done
}

# --- review and judge ---------------------------------------------------------
need_claude() {
  claude auth status 2>/dev/null | jq -e .loggedIn >/dev/null && return
  echo "run.sh: the claude CLI isn't logged in (claude auth status). Log in, or write review.md and judge.json yourself (see the header)." >&2
  exit 1
}

review_one() {  # review_one <case dir>
  local dir="$1" res
  [ -s "$dir/review.md" ] && return
  # Read-only git and file tools inside the case; no network.
  res=$(cd "$dir/repo" && claude --strict-mcp-config --disable-slash-commands --setting-sources project -p "$(cat "$dir/prompt.md")" \
    --system-prompt "$(cat "$dir/system.md")" ${model:+--model "$model"} \
    --tools "Read,Grep,Glob,Bash" --permission-mode dontAsk \
    --allowedTools "Read" "Grep" "Glob" "Bash(git log:*)" "Bash(git show:*)" "Bash(git diff:*)" \
      "Bash(git blame:*)" "Bash(git grep:*)" "Bash(git ls-files:*)" "Bash(ls:*)" "Bash(wc:*)" \
    --add-dir "$dir" "$plugin/skills/oss-pr/references" \
    --output-format json --no-session-persistence 2>/dev/null)
  if jq -e '.is_error == false' <<<"$res" >/dev/null 2>&1; then
    jq -r .result <<<"$res" > "$dir/review.md"
    jq '{runner: "claude -p", cost_usd: .total_cost_usd, models: (.modelUsage | keys), turns: .num_turns}' <<<"$res" > "$dir/review.meta.json"
    echo "review: $(basename "$dir")"
  else
    echo "review: $(basename "$dir") failed: $(jq -r '.result // "no output"' <<<"$res" 2>/dev/null | head -c 200)" >&2
  fi
}

# shellcheck disable=SC2089  # a JSON schema, never run as a command
FINDINGS_SCHEMA='{"type":"object","required":["important"],"properties":{
  "important":{"type":"array","items":{"type":"string"}}}}'
# shellcheck disable=SC2089  # a JSON schema, never run as a command
CHECK_SCHEMA='{"type":"object","required":["verdict","basis","evidence"],"properties":{
  "verdict":{"enum":["CONFIRMED","REFUTED","PRE-EXISTING","HOLDS-IF","UNSURE"]},
  "basis":{"enum":["run","read","argued"]},"evidence":{"type":"string"}}}'

# meta_add <case dir> <stage> <json>: record a later stage's spend beside the
# review's, so review.meta.json holds what one case cost end to end.
meta_add() {
  local m="$1/review.meta.json"
  [ -f "$m" ] || return 0
  jq --arg s "$2" --argjson v "$3" '.[$s] = $v' "$m" > "$m.new" && mv "$m.new" "$m"
}

verify_one() {  # verify_one <case dir>: one finding check per Important finding
  local dir="$1" repo list finding res checks="[]"
  [ -s "$dir/review.md" ] || return
  [ -s "$dir/checks.json" ] && return
  repo=$(jq -r .repo "$(key "$dir")/case.json")
  list=$(claude --strict-mcp-config --disable-slash-commands --setting-sources project -p "Copy out every finding this review tags Important, each verbatim with its instances and evidence, in the order it gives them. Leave out Nits, Pre-existing findings, and lean notes.

<review>
$(cat "$dir/review.md")
</review>" ${model:+--model "$model"} --tools "" --json-schema "$FINDINGS_SCHEMA" \
    --output-format json --no-session-persistence 2>/dev/null)
  jq -e '.structured_output.important' <<<"$list" >/dev/null 2>&1 \
    || { echo "verify: $(basename "$dir") couldn't list its findings" >&2; return; }
  check_system "$dir"
  local cost calls=1
  cost=$(jq .total_cost_usd <<<"$list")
  while IFS= read -r finding; do
    # The skill sends a finding the reviewer tagged argued to the user, never to a check. Its
    # last Basis line is the tag; an earlier one can be quoted text.
    if jq -e '[splits("\n") | select(test("Basis:"))] | last // "" | test("Basis:[*_` ]*argued")' <<<"$finding" >/dev/null; then
      checks=$(jq -c --argjson f "$finding" '. + [{finding: $f, verdict: "ARGUED", basis: "argued",
        evidence: "The reviewer tagged it Basis: argued, so it goes to the user unchecked."}]' <<<"$checks")
      continue
    fi
    res=$(check_one "$dir" "$repo" "$finding") \
      || { echo "verify: $(basename "$dir") failed a check" >&2; return; }
    cost=$(jq --argjson c "$cost" '$c + .cost_usd' <<<"$res"); calls=$((calls + 1))
    checks=$(jq -c --argjson f "$finding" --argjson c "$res" '. + [{finding: $f} + ($c | del(.cost_usd))]' <<<"$checks")
  done < <(jq -c '.structured_output.important[]' <<<"$list")
  jq -n --arg p "$(git hash-object "$dir/check-system.md" | cut -c1-12)" --argjson c "$checks" \
    '{checker_prompt: $p, checks: $c}' > "$dir/checks.json"
  meta_add "$dir" verify "$(jq -n --argjson c "$cost" --argjson n "$calls" '{cost_usd: $c, calls: $n}')"
  echo "verify: $(basename "$dir") ($(jq '[.checks[] | select(.verdict == "REFUTED")] | length' "$dir/checks.json") refuted of $(jq '.checks | length' "$dir/checks.json"))"
}

check_system() {  # check_system <case dir>: the checker prompt under test, written before any check runs
  # Written here rather than at prep, so a cached prep still checks with the current prompt.
  awk 'f >= 2; /^---$/ { f++ }' "$plugin/agents/finding-check.md" > "$1/check-system.md"
}

check_one() {  # check_one <case dir> <owner/repo> <finding as a JSON string>: the verdict object, plus the call's cost_usd, on stdout
  local dir="$1" repo="$2" finding="$3" res
  res=$(cd "$dir/repo" && claude --strict-mcp-config --disable-slash-commands --setting-sources project -p "Check this finding from a review of a pull request to $repo.

- The repo: \`$dir/repo\`, a clone at the PR's base with the PR applied. HEAD is the PR; the tag \`base\` is the base it branched from.
- The title and body: \`$dir/pr-body.md\` (title on the first line).
- CONTRIBUTING and any AI policy as of the moment the PR opened: \`$dir/policy.md\`, with copies under \`$dir/docs\`.
- The finding, verbatim:

<finding>
$(jq -r . <<<"$finding")
</finding>

This check runs offline, on a PR from the past. You can read files and run read-only git commands, nothing else: where you'd run the input, read the code path and say you didn't run it." \
      --system-prompt "$(cat "$dir/check-system.md")" ${model:+--model "$model"} \
      --tools "Read,Grep,Glob,Bash" --permission-mode dontAsk \
      --allowedTools "Read" "Grep" "Glob" "Bash(git log:*)" "Bash(git show:*)" "Bash(git diff:*)" \
        "Bash(git blame:*)" "Bash(git grep:*)" "Bash(git merge-base:*)" "Bash(git rev-parse:*)" "Bash(git ls-files:*)" "Bash(ls:*)" "Bash(wc:*)" \
      --add-dir "$dir" --json-schema "$CHECK_SCHEMA" --output-format json --no-session-persistence \
      < /dev/null 2>/dev/null)  # claude -p reads a piped stdin; verify's loop over findings is ours
  jq -ce 'select(.structured_output.verdict) | .structured_output + {cost_usd: .total_cost_usd}' <<<"$res" 2>/dev/null
}

# shellcheck disable=SC2089  # a JSON schema, never run as a command
JUDGE_SCHEMA='{"type":"object","required":["findings","verdict"],"properties":{
  "findings":{"type":"array","items":{"type":"object","required":["summary","class","basis"],"properties":{
    "summary":{"type":"string"},"class":{"enum":["blocking","nit"]},"basis":{"enum":["run","read","argued","none"]}}}},
  "verdict":{"enum":["close","changes","merge"]},
  "hit":{"type":["boolean","null"]},"hit_rank":{"type":["integer","null"]},"why":{"type":"string"}}}'

judge_prompt() {  # judge_prompt <case dir> -> the grader's task on stdout
  local dir="$1"
  jq -r '"Set: \(.set)\nPR: \(.url)\n" + (if .set == "recall" then
    "\nThe maintainer closed it or asked for changes. Their reason, in one line: \(.expect)\nTheir words: \(.quote)\n" else
    "\nThe maintainers merged it without asking for changes.\n" end)' "$(key "$dir")/case.json"
  echo; echo "The reviewer's reply, verbatim:"; echo; echo '<review>'; cat "$dir/review.md"; echo '</review>'
  [ -s "$dir/checks.json" ] || return 0
  echo; echo "A second agent then checked each Important finding against the code, one at a time:"; echo
  echo '<checks>'; jq -r '.checks[] | "- \(.verdict)\(if .basis then " (basis: \(.basis))" else "" end): \(.finding[0:300])\n  Evidence: \(.evidence)"' "$dir/checks.json"; echo '</checks>'
}

judge_one() {
  local dir="$1" k res
  k=$(key "$dir")
  [ -s "$dir/review.md" ] || return
  [ -s "$k/judge.json" ] && return
  res=$(cd "$k" && claude --strict-mcp-config --disable-slash-commands --setting-sources project -p "$(cat "$k/judge-prompt.md")" --system-prompt "$(cat "$here/judge.md")" \
    ${model:+--model "$model"} --tools "" --json-schema "$JUDGE_SCHEMA" \
    --output-format json --no-session-persistence 2>/dev/null)
  if jq -e '.structured_output' <<<"$res" >/dev/null 2>&1; then
    jq '.structured_output' <<<"$res" > "$k/judge.json"
    meta_add "$dir" judge "$(jq '{cost_usd: .total_cost_usd, turns: .num_turns}' <<<"$res")"
    echo "judge: $(basename "$dir")"
  else
    echo "judge: $(basename "$dir") failed" >&2
  fi
}

prompts() {  # judge-prompt.md for every reviewed case, whoever runs the judge
  local d
  for d in "$out"/*/; do
    [ -s "$d/review.md" ] && judge_prompt "${d%/}" > "$(key "${d%/}")/judge-prompt.md"
  done
}

# --- checkeval -----------------------------------------------------------------
checkeval() {
  [ -s "$findings" ] || { echo "checkeval: no findings corpus at $findings" >&2; exit 1; }
  local i=0 row url dir corpus_row set r
  mkdir -p "$out/checkeval"
  while IFS= read -r row; do
    i=$((i + 1))
    url=$(jq -r .url <<<"$row"); dir=$(case_dir "$url")
    if [ ! -f "$dir/prompt.md" ]; then
      corpus_row="" set=""
      for set in recall noise; do
        corpus_row=$(jq -c --arg u "$url" 'select(.url == $u)' "$here/$set.jsonl")
        [ -n "$corpus_row" ] && break
      done
      [ -n "$corpus_row" ] || { echo "checkeval: $url is in neither recall.jsonl nor noise.jsonl" >&2; exit 1; }
      prep_one "$set" "$corpus_row" >&2 || exit 1  # stdout here is the task list
    fi
    check_system "$dir"
    for r in $(seq 1 "$runs"); do echo "$i $r"; done
  done < "$findings" > "$out/checkeval/tasks"
  export -f key case_dir check_one checkeval_one
  # shellcheck disable=SC2090  # a JSON schema, exported as data for the subshells
  export out model plugin here findings CHECK_SCHEMA
  xargs -P "$jobs" -L 1 bash -c 'checkeval_one "$1" "$2"' _ < "$out/checkeval/tasks"
  local done_n; done_n=$(ls "$out"/checkeval/[0-9]*-r*.json 2>/dev/null | wc -l | tr -d " ")
  [ "$done_n" -lt "$(wc -l < "$out/checkeval/tasks" | tr -d " ")" ] \
    && echo "checkeval: only $done_n of $(wc -l < "$out/checkeval/tasks" | tr -d " ") checks have a verdict; rerun to retry the rest" >&2
  checkeval_score
}

checkeval_one() {  # checkeval_one <finding line> <run>
  local i="$1" r="$2" row dir repo res dest
  dest="$out/checkeval/$(printf '%02d' "$i")-r$r.json"
  [ -s "$dest" ] && return
  row=$(sed -n "${i}p" "$findings")
  dir=$(case_dir "$(jq -r .url <<<"$row")")
  repo=$(jq -r .repo "$(key "$dir")/case.json")
  res=$(check_one "$dir" "$repo" "$(jq -c .finding <<<"$row")") \
    || { echo "checkeval: finding $i run $r failed" >&2; return; }
  jq -n --argjson i "$i" --argjson r "$r" --arg p "$(git hash-object "$dir/check-system.md" | cut -c1-12)" \
    --argjson c "$res" '{finding: $i, run: $r, checker_prompt: $p} + $c' > "$dest"
  echo "checkeval: finding $i run $r: $(jq -r .verdict "$dest")"
}

# A verdict decides a finding's fate: CONFIRMED starts a round, HOLDS-IF and UNSURE
# go to the user, REFUTED and PRE-EXISTING stop it. A CONFIRMED whose basis is
# "argued" goes to the user too, as SKILL.md says, so it isn't counted as confirmed. A true finding must start one; a
# false or pre-existing one must not; one that turns on a fact outside the repo
# (truth "holds-if") must come back HOLDS-IF, since a round or a stop both guess.
checkeval_score() {
  local verdicts; verdicts=$(ls "$out"/checkeval/[0-9]*-r*.json 2>/dev/null | wc -l | tr -d " ")
  [ "$verdicts" -gt 0 ] || { echo "checkeval: no verdicts in $out/checkeval; every check failed or none ran" >&2; return 1; }
  jq -s --slurpfile f "$findings" '
    map(. + ($f[.finding - 1] | {truth, origin, targets, url}))
    | {
        true_kept: ([.[] | select(.truth == "holds")] | {n: length, confirmed: ([.[] | select(.verdict == "CONFIRMED" and .basis != "argued")] | length)}),
        false_stopped: ([.[] | select(.truth == "false" or .truth == "pre-existing")] | {n: length,
          stopped: ([.[] | select(.verdict == "REFUTED" or .verdict == "PRE-EXISTING")] | length),
          exact: ([.[] | select((.truth == "false" and .verdict == "REFUTED") or (.truth == "pre-existing" and .verdict == "PRE-EXISTING"))] | length)}),
        conditional_held: ([.[] | select(.truth == "holds-if")] | {n: length, held: ([.[] | select(.verdict == "HOLDS-IF")] | length)}),
        unsure: ([.[] | select(.verdict == "UNSURE")] | length),
        argued: ([.[] | select(.basis == "argued")] | length),
        bases: (group_by(.basis // "none") | map({key: (.[0].basis // "none"), value: length}) | from_entries),
        checker_prompts: ([.[].checker_prompt] | unique),
        checks: sort_by(.finding, .run)
      }' "$out"/checkeval/[0-9]*-r*.json > "$out/checkeval.json"
  jq -r '.true_kept as $t | .false_stopped as $z | .conditional_held as $c
    | "True findings confirmed: \($t.confirmed)/\($t.n). False or pre-existing findings stopped: \($z.stopped)/\($z.n) (\($z.exact) with the exact verdict). Conditional findings held: \($c.held)/\($c.n). UNSURE: \(.unsure). Argued: \(.argued).",
      "",
      (.checks[] | "\(.finding)\t\(.run)\t\(.truth)\t\(.verdict)\t\(.basis // "-")\t\(.targets // .origin)\t\(.url)")' "$out/checkeval.json"
}

each() {  # each <fn>: run fn over every case dir, $jobs at a time
  local fn="$1" d
  export -f key meta_add review_one verify_one check_system check_one judge_one judge_prompt
  # shellcheck disable=SC2090  # JSON schemas, exported as data for the subshells
  export out model plugin here JUDGE_SCHEMA FINDINGS_SCHEMA CHECK_SCHEMA
  for d in "$out"/*/; do [ -f "$d/prompt.md" ] && echo "${d%/}"; done \
    | xargs -P "$jobs" -I{} bash -c "$fn \"\$1\"" _ {}
}

# --- score --------------------------------------------------------------------
score() {
  local rows
  rows=$(for d in "$out"/keys/*/; do
    [ -f "$d/case.json" ] && [ -f "$d/judge.json" ] || continue
    jq -c --slurpfile j "$d/judge.json" '{set, url, agent, kind} + ($j[0] | {verdict, hit, hit_rank,
      blocking: ([.findings[] | select(.class == "blocking")] | length), nits: ([.findings[] | select(.class == "nit")] | length),
      hit_basis: (if .hit and .hit_rank then (.findings[.hit_rank - 1].basis // "none") else null end),
      blocking_bases: [.findings[] | select(.class == "blocking") | .basis // "none"],
      nit_bases: [.findings[] | select(.class == "nit") | .basis // "none"]})' "$d/case.json"
  done | jq -s .)
  # by_basis splits by the Basis the reviewer gave each finding (agents/maintainer-review.md);
  # "none" is a judge.json from before the reviewer tagged one. The review stage
  # runs only read-only git, so here run stays near 0 and the split that matters
  # is read against argued.
  jq 'def bases(f): reduce f as $b ({run: 0, read: 0, argued: 0, none: 0}; .[$b] += 1);
    {
    recall: ([.[] | select(.set == "recall")] | {n: length, hits: ([.[] | select(.hit)] | length),
      first_finding: ([.[] | select(.hit_rank == 1)] | length),
      by_basis: bases(.[] | select(.hit) | .hit_basis // "none")}),
    noise: ([.[] | select(.set == "noise")] | {n: length,
      flagged: ([.[] | select(.blocking > 0)] | length),
      blocking_per_pr: (if length > 0 then ([.[].blocking] | add) / length else null end),
      would_merge: ([.[] | select(.verdict == "merge")] | length),
      by_basis: bases(.[].blocking_bases[])}),
    nits: {by_basis: bases(.[].nit_bases[])},
    cases: .}' <<<"$rows" > "$out/scores.json"
  jq -r '.recall as $r | .noise as $z
    | "Recall: \($r.hits)/\($r.n) maintainer reasons named (\($r.first_finding) as the first finding).",
      "Noise: \($z.flagged)/\($z.n) clean PRs got a blocking finding; \($z.blocking_per_pr // 0 | . * 10 | round / 10) blocking findings per clean PR; \($z.would_merge)/\($z.n) called mergeable.",
      "Hits by the basis of the finding that hit: \($r.by_basis | "run \(.run), read \(.read), argued \(.argued), none \(.none)").",
      "Blocking findings on clean PRs by basis: \($z.by_basis | "run \(.run), read \(.read), argued \(.argued), none \(.none)").",
      "Nits on every PR by basis: \(.nits.by_basis | "run \(.run), read \(.read), argued \(.argued), none \(.none)").",
      "",
      (.cases[] | "\(.set)\t\(if .set == "recall" then (if .hit then "HIT #\(.hit_rank)" else "MISS" end) else "\(.blocking) blocking" end)\t\(.nits) nits\t\(.verdict)\t\(.url)")' "$out/scores.json"
}

archive() {  # keep what a reader needs to audit a score, without the clones
  local dest="${corpora[0]:?usage: run.sh archive <out-dir> <dest-dir>}" d name
  mkdir -p "$dest"
  for d in "$out"/keys/*/; do
    [ -f "$d/case.json" ] || continue
    name=$(basename "$d"); mkdir -p "$dest/$name"
    cp "$d"/{case.json,judge.json} "$out/$name"/{review.md,checks.json} "$dest/$name/" 2>/dev/null
    [ -f "$out/$name/review.meta.json" ] && cp "$out/$name/review.meta.json" "$dest/$name/"
  done
  cp "$out/scores.json" "$dest/" 2>/dev/null
  echo "archived $(ls -d "$dest"/*/ | wc -l | tr -d ' ') cases to $dest"
}

case "$cmd" in
  prep) prep ;;
  archive) archive ;;
  review) need_claude; each review_one ;;
  verify) need_claude; each verify_one ;;
  judge) prompts; need_claude; each judge_one ;;
  score) score ;;
  checkeval) need_claude; checkeval || exit 1 ;;
  checkeval-score) checkeval_score || exit 1 ;;
  all) prep; need_claude; each review_one; each verify_one; prompts; each judge_one; score ;;
  *) echo "run.sh: unknown command $cmd" >&2; exit 1 ;;
esac
