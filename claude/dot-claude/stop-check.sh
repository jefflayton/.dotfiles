#!/bin/bash
# Claude Code Stop hook: run the repo's pre-commit hooks (prek) on uncommitted
# files. Exit 2 hands the failures back to Claude to fix.
# Only under ~/dev, because hooks are code from the repo.

input=$(cat)
# Already continuing because of this hook: don't loop.
[[ $(jq -r '.stop_hook_active // false' <<<"$input") == true ]] && exit 0
cd "$(jq -r '.cwd // empty' <<<"$input")" 2>/dev/null || exit 0
root=$(git rev-parse --show-toplevel 2>/dev/null) && cd "$root" || exit 0
[[ $root == "$HOME"/dev/* ]] || exit 0
[[ -f .pre-commit-config.yaml || -f prek.toml ]] || exit 0

files=()
while IFS= read -r f; do
  [[ -f $f ]] && files+=("$f") # deleted files are listed too
done < <(if [[ -d .jj ]]; then jj diff --name-only
         else git diff --name-only HEAD; git ls-files --others --exclude-standard; fi)
((${#files[@]})) || exit 0

# Check each state once, so questions in a repo with uncommitted work stay fast.
seen="$HOME/.cache/claude-stop-check/$(shasum <<<"$root" | cut -c1-16)"
state=$( (git rev-parse HEAD; shasum -- "${files[@]}") | shasum)
[[ $(cat "$seen" 2>/dev/null) == "$state" ]] && exit 0
mkdir -p "${seen%/*}"

# mise x: this repo's tool versions, whatever directory Claude was started in.
out=$(mise x -- prek run --stage pre-commit --color never --files "${files[@]}" 2>&1)
status=$?
echo "$state" >"$seen"
((status == 0)) && exit 0
{
  echo "Pre-commit checks failed on the uncommitted files. Fix what your changes caused; report anything that was already broken instead of fixing it."
  tail -n 80 <<<"$out"
} >&2
exit 2
