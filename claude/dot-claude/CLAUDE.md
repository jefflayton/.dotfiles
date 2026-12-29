# Working preferences

- Version control is jj when the repo has a `.jj` directory: use `jj`, not `git add`, `git commit` or `git checkout`. A detached HEAD is normal there.
- Commit with `fish -c 'jc -m "message"'`. It runs the pre-commit hooks, then `jj commit`. In a repo without `.jj`, use git.
- Make one commit per logical change.
- Don't push, or open or merge a PR, unless I ask.
- Tools come from mise. Look for a task with `mise tasks` before running a tool directly, and don't install global tools with brew or npm.
- Use the package manager the repo's lockfile belongs to (npm, pnpm or deno).
- Secrets live in fnox. Never print them, and never put a value on a command line: `fnox set KEY` reads it from stdin.
- `~/.config/<app>` is a symlink into `~/.dotfiles`, a public repo. Nothing private or work-specific goes there except in gitignored `local.*` files.
