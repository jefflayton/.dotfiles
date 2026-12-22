#!/usr/bin/env bash
# Side pane for pr-chain: shows description-adjacent facts tuicr lacks (labels, approvals, state) for the PR
# pr-chain.sh is currently on. Follows $PR_CHAIN_STATE (a file holding "owner/repo#N", or "done").
set -u
state=${PR_CHAIN_STATE:?}
last=
while :; do
  cur=$(cat "$state" 2>/dev/null)
  [[ $cur == done ]] && exit 0
  if [[ -n $cur && $cur != "$last" ]]; then
    last=$cur
    card=$(printf '\033[2m%s\033[0m\n' "$cur"; gh pr view "${cur#*#}" -R "${cur%#*}" --json title,author,state,isDraft,labels,reviewDecision,latestReviews,reviewRequests,headRefName,baseRefName --jq '
      def c($n; $s): "\u001b[\($n)m\($s)\u001b[0m";
      c(1; .title), c(2; "\(.author.login)  \(.headRefName) → \(.baseRefName)"),
      "\(.state)\(if .isDraft then " (draft)" else "" end)  \(c(1; .reviewDecision // "NO DECISION"))", "",
      c(1; "Labels"), (if (.labels|length)==0 then c(2; "  none") else (.labels[] | "  \(.name)") end), "",
      c(1; "Reviews"), (if (.latestReviews|length)==0 then c(2; "  none") else (.latestReviews[] |
        "  \(if .state=="APPROVED" then c(32; "✓") elif .state=="CHANGES_REQUESTED" then c(31; "✗") else c(33; "•") end) \(.author.login) \(c(2; .state|ascii_downcase))") end), "",
      c(1; "Requested"), (if (.reviewRequests|length)==0 then c(2; "  none") else (.reviewRequests[] | "  \(.login // .name)") end)
    ' 2>/dev/null || echo 'could not load PR')
    printf '\033[2J\033[H%s\n\n\033[1mDescription\033[0m\n' "$card"
    # Fit the rest of the pane: strip CRs and HTML comments (PR templates), wrap, cut with a marker.
    room=$(( $(tput lines) - $(wc -l <<<"$card") - 4 ))
    body=$(gh pr view "${cur#*#}" -R "${cur%#*}" --json body --jq .body 2>/dev/null | tr -d '\r' \
      | perl -0pe 's/<!--.*?-->//gs' | cat -s)
    # Render markdown with glow when installed; otherwise plain wrapped text.
    cols=$(( $(tput cols) - 1 ))
    if command -v glow >/dev/null; then body=$(glow -s dark -w "$cols" - <<<"$body" | cat -s | sed '/./,$!d')
    else body=$(fold -s -w "$cols" <<<"$body"); fi
    if [[ -z ${body//[[:space:]]/} ]]; then printf '\033[2m  none\033[0m\n'
    elif (( $(wc -l <<<"$body") > room )); then head -n "$room" <<<"$body"; printf '\033[2m… truncated\033[0m\n'
    else echo "$body"; fi
  fi
  sleep 0.5
done
