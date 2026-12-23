#!/usr/bin/env bash
# PR card: the facts tuicr lacks (labels, approvals, state) and the description, rendered by rex/preview.
# Usage: pr-card.sh owner/repo#N   shows one PR (gh-dash V)
#        pr-card.sh                follows $PR_CHAIN_STATE, a file holding "owner/repo#N" or "done"
set -u
ref=${1:-}
[[ -n $ref ]] || : "${PR_CHAIN_STATE:?}"
dir=$(mktemp -d -t pr-card) || exit 1
card=$dir/card.md

write_card() { # rename into place so the preview never reads half a file
  gh pr view "${1#*#}" -R "${1%#*}" --json title,author,state,isDraft,labels,reviewDecision,latestReviews,reviewRequests,headRefName,baseRefName,body --jq '
    def esc: gsub("(?<c>[\\\\`*_\\[\\]<>$~|#&])"; "\\\(.c)");
    def tag($t; $s): "<\($t)>\($s)</\($t)>";
    def list: if length == 0 then "none" else join(", ") end;
    "# \(.title | esc)", "",
    "'"$1"' by **\(.author.login | esc)**, `\(.headRefName)` → `\(.baseRefName)`", "",
    "- **State:** \(.state | ascii_downcase)\(if .isDraft then " (draft)" else "" end), \(
      if .reviewDecision == "APPROVED" then tag("good"; "approved")
      elif .reviewDecision == "CHANGES_REQUESTED" then tag("bad"; "changes requested")
      elif .reviewDecision == "REVIEW_REQUIRED" then tag("wait"; "review required")
      else "no decision" end)",
    "- **Labels:** \([.labels[] | "`\(.name)`"] | list)",
    "- **Reviews:** \([.latestReviews[] | "\(if .state == "APPROVED" then tag("good"; "✓") elif .state == "CHANGES_REQUESTED" then tag("bad"; "✗") else tag("wait"; "•") end) \(.author.login | esc) (\(.state | ascii_downcase | gsub("_"; " ")))"] | list)",
    "- **Requested:** \([.reviewRequests[] | .login // .name | esc] | list)",
    "", "---", "",
    (.body | gsub("\r"; "") | if test("\\S") then . else "*No description.*" end)
  ' > "$dir/new" 2>/dev/null || echo "Could not load $1" > "$dir/new"
  mv "$dir/new" "$card"
}

echo 'Loading…' > "$card"
# exec below keeps this PID, so $$ is the preview: stop when it exits, and stop it when the chain ends.
(
  last=
  while kill -0 $$ 2>/dev/null; do
    cur=${ref:-$(cat "$PR_CHAIN_STATE" 2>/dev/null)}
    [[ $cur == done ]] && break
    if [[ -n $cur && $cur != "$last" ]]; then last=$cur; write_card "$cur"; fi
    sleep 0.5
  done
  rm -rf "${dir:?}"
  kill $$ 2>/dev/null
) &
exec node "$HOME/.config/rex/preview/preview.mjs" "$card" --card
