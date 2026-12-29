#!/bin/bash
# Self-check for dot-claude/stop-check.sh, in throwaway repos under a temp dir
# (left for the OS to clean up). Only the hook itself sees the fake home.
hook="$(cd "$(dirname "$0")" && pwd)/dot-claude/stop-check.sh"
tmp=$(mktemp -d) && tmp=$(cd "$tmp" && pwd -P) || exit 1
# mise still needs its real dirs to find prek
export MISE_CONFIG_DIR=$HOME/.config/mise MISE_DATA_DIR=$HOME/.local/share/mise MISE_STATE_DIR=$HOME/.local/state/mise
fail=0
expect() { # expected-exit description dir [stop_hook_active]
  jq -n --arg d "$3" --argjson a "${4:-false}" '{cwd:$d,stop_hook_active:$a}' | HOME=$tmp "$hook" >/dev/null 2>"$tmp/err"
  local got=$?
  # a block must come from the "nobad" check, not from a broken tool
  if ((got == $1)) && { ((got == 0)) || grep -q nobad "$tmp/err"; }; then echo "ok   $2"; else echo "FAIL $2 (exit $got, want $1)"; cat "$tmp/err"; fail=1; fi
}
repo() { # dir vcs
  mkdir -p "$1/sub dir" && cd "$1" && git init -q . || exit 1
  if [[ $2 == jj ]]; then jj git init --colocate --quiet || exit 1; fi
  printf '%s\n' 'repos:' '  - repo: local' '    hooks:' '      - {id: nobad, name: nobad, language: pygrep, entry: BAD, files: "txt$"}' >.pre-commit-config.yaml
  git add . && git -c user.name=t -c user.email=t@example.com commit -qm init
}
for vcs in jj git; do
  r="$tmp/dev/org/$vcs"; repo "$r" $vcs
  expect 0 "$vcs: clean repo" "$r"
  echo BAD >"$r/sub dir/a b.txt"
  expect 0 "$vcs: already continuing" "$r" true
  expect 2 "$vcs: bad file, run from a subdirectory" "$r/sub dir"
  expect 0 "$vcs: same state is not checked twice" "$r"
  echo good >"$r/sub dir/a b.txt"
  expect 0 "$vcs: fixed file" "$r"
  echo BAD again >"$r/sub dir/a b.txt"
  expect 2 "$vcs: broken again" "$r"
done
repo "$tmp/elsewhere" git; echo BAD >"$tmp/elsewhere/a.txt"
expect 0 "outside ~/dev" "$tmp/elsewhere"
expect 0 "missing directory" "$tmp/nope"
exit $fail
