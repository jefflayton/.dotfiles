#!/usr/bin/env bash
# Review PRs across repos back-to-back in tuicr. Refs: alias#N, owner/repo#N, a PR URL,
# or a whole stack: a .../stack/N URL, owner/repo/stack/N, alias/stack/N (open PRs, bottom first).
# Aliases live in ~/.config/gh-dash/local/pr-chain-aliases ("name = owner/repo"), gitignored.
# Usage: pr-chain.sh tma#622 tmw#154 ...    |    pr-chain.sh --aliases
set -euo pipefail
file=${PR_CHAIN_ALIASES:-$HOME/.config/gh-dash/local/pr-chain-aliases}
if [[ ${1:-} == --aliases ]]; then grep -v '^\s*\(#\|$\)' "$file"; exit; fi
[[ $# -gt 0 ]] || { echo "usage: pr-chain.sh ref... | --aliases" >&2; exit 2; }
# $PR_CHAIN_STATE: set by the rex pr_chain action so pr-card.sh can follow along.
trap '[[ -z ${PR_CHAIN_STATE:-} ]] || echo done > "$PR_CHAIN_STATE"' EXIT
alias_repo() {
  local repo
  repo=$(awk -F'[ \t]*=[ \t]*' -v k="$1" '$1==k{print $2}' "$file")
  [[ -n $repo ]] || { echo "unknown alias: $1 (see --aliases)" >&2; return 1; }
  echo "$repo"
}
resolve() {
  local ref=$1 name repo
  if [[ $ref =~ ^(https://github.com/)?([^/#]+(/[^/#]+)?)/stack/([0-9]+)$ ]]; then
    name=${BASH_REMATCH[2]}
    if [[ $name == */* ]]; then repo=$name; else repo=$(alias_repo "$name") || return 1; fi
    gh api "repos/$repo/stacks/${BASH_REMATCH[4]}" \
      --jq ".pull_requests[] | select(.state==\"open\") | \"$repo#\\(.number)\""
    return
  fi
  if [[ $ref =~ ^https://github.com/([^/]+/[^/]+)/pull/([0-9]+) ]]; then echo "${BASH_REMATCH[1]}#${BASH_REMATCH[2]}"; return; fi
  [[ $ref =~ ^(.+)#([0-9]+)$ ]] || { echo "bad ref: $ref" >&2; return 1; }
  name=${BASH_REMATCH[1]}
  if [[ $name == */* ]]; then repo=$name
  else repo=$(alias_repo "$name") || return 1
  fi
  echo "$repo#${BASH_REMATCH[2]}"
}
refs=(); for r in "$@"; do
  out=$(resolve "$r") || exit 1
  [[ -n $out ]] || { echo "no open PRs for: $r" >&2; exit 1; }
  while IFS= read -r line; do refs+=("$line"); done <<<"$out"
done # resolve all first: fail before any review opens
printf 'chain: %s\n' "${refs[*]}"
for r in "${refs[@]}"; do
  [[ -z ${PR_CHAIN_STATE:-} ]] || echo "$r" > "$PR_CHAIN_STATE"
  tuicr pr "$r" || break
done
