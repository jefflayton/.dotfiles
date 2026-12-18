#!/usr/bin/env bash
# Review a PR's whole stack in tuicr, bottom to top. Usage: stack-review.sh owner/repo PR
# shortcut: stack = open PRs chained by base/head branch name, same-repo only; no gh-stack needed.
set -euo pipefail
repo=$1 n=$2
prs=$(gh pr list -R "$repo" --state open --limit 200 --json number,headRefName,baseRefName)
pick() { jq -r --arg k "$1" --arg v "$2" --arg o "$3" '[.[]|select((.[$k]|tostring)==$v)|.[$o]|tostring][0] // empty' <<<"$prs"; }
chain=("$n")
cur=$n
for _ in {1..50}; do # below: the PR whose head is our base
  p=$(pick headRefName "$(pick number "$cur" baseRefName)" number); [[ -z $p ]] && break
  chain=("$p" "${chain[@]}"); cur=$p
done
cur=$n
for _ in {1..50}; do # above: the PR whose base is our head
  p=$(pick baseRefName "$(pick number "$cur" headRefName)" number); [[ -z $p ]] && break
  chain+=("$p"); cur=$p
done
echo "stack: ${chain[*]}"
for p in "${chain[@]}"; do tuicr pr "$repo#$p" || break; done
