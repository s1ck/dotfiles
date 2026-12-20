# Zellij/worktree workflow — design

## Status
- Done: design approved 2026-12-20.
- Done: Tasks 1–3 implemented, reviewed, review fixes in; suite green.
- Done: trial on this machine passed (user, 2026-12-20); README section added.
- Done: `zj` attaches with `--force-run-commands`, so restored sessions start their commands.
- Next: none. Deferred minors: same-named folders share a session name; `git wtlink` with a relative path from a subdirectory; untested failure paths.

## Why
One branch = one worktree = one zellij session with its own Claude, so parallel
agents never share a checkout. Untracked local files (`devenv.local`, `.envrc`)
must follow into new worktrees, or the worktree doesn't work.

## Goals
- `git wt` / `git swt` link the repo's listed local files into a new worktree.
- `zj` opens (or reattaches to) a session for the current worktree with a fixed layout.
- `git wtrm` also removes that worktree's session.

## Non-goals
- `gwt` opening a session itself (user: keep separate; Java work uses IntelliJ).
- Per-branch copies of local files (`wt.copy`): not needed, link only.
- hx in the layout.

## Anti-goals
- Publishing which local files a work repo has: the list lives in each repo's untracked `.git/config`.
- Killing a session whose worktree still has uncommitted changes.

## Approaches
1. **Link from the main checkout via `wt.link` (picked).** One copy, shared by all worktrees; list stored per repo in git config.
2. Copy per worktree: drifts, credentials updated N times. Not needed.
3. Keep local files outside the repo, loaded by a tracked `.envrc`: changes how the team repo works.

## Decisions
- `git config --add wt.link <path>` (relative to the repo root), any number of entries.
- On new worktree: `ln -s <main>/<path> <worktree>/<path>`; skip with a note if the source is missing; never overwrite an existing file.
- If `.envrc` was linked and `direnv` exists: `direnv allow <worktree>`.
- Linked paths go into `.git/info/exclude` (unless already ignored), else `git worktree remove` refuses the worktree.
- `switch-wt` returning an existing worktree does not relink.
- `zj`: session name = top-level folder name of the current git worktree (else `$PWD`'s name).
  Outside zellij: attach if a session with that name exists, else create it with layout `dev` in that folder.
  Inside zellij (`$ZELLIJ` set): new tab with layout `dev`, cwd = that folder, tab name = session name.
- Layout `dev` (`~/.config/zellij/layouts/dev.kdl`): one tab, vertical split — claude 50% (focused), shell 25%, lazygit 25%; default tab bar and status bar.
- claude and lazygit run through `~/bin/envrun`, which loads the pane folder's direnv env: zellij starts pane commands without a shell, so they would inherit the env of wherever `zj` ran.
- `wtrm`: remove the worktree first (git refuses a dirty one), handle the branch, then `zellij delete-session --force <folder name>` as the last step; inside that same session, skip it and print the command instead.

## Left to the builder
- Exact alias/function bodies, test structure (zellij stubbed in tests).
