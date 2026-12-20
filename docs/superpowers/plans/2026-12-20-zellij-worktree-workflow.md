# Zellij/worktree workflow Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Link local files into new worktrees, add `zj` with a 3-pane layout, and let `wtrm` remove the session.

**Architecture:** A new git alias `wtlink <dir>` does the linking; `wt` and `switch-wt` call it. `zj` is a zsh function in `functions.zsh`; the layout is a linked file under `home/.config/zellij/layouts/`. `wtrm` deletes the session after removing the worktree.

**Tech Stack:** git aliases (sh), zsh, zellij 0.46 KDL layouts, bash test harness in `tests/`.

**Spec:** `docs/superpowers/specs/2026-12-20-zellij-worktree-workflow-design.md`

## Global Constraints
- Trial first: do not commit anything until the user says it sticks.
- No private names in tracked files (`tests/configs-test.sh` checks `.private-patterns`).
- Suite: `tests/run.sh` green; `shellcheck` clean on touched shell files.

## Review Focus
- A `wt.link` entry whose target already exists in the worktree (tracked file of the same name) must not be overwritten.
- Paths with subdirectories (`conf/devenv.local`): parent dir exists in the worktree only if tracked; create it.
- `wtrm` on a dirty worktree must not kill the session (git refuses first, `set -e` stops).
- `zj` outside a git repo falls back to `$PWD`.
- `zj` when only an exited (resurrectable) session exists: attach resurrects it.

---

### Task 1: `wtlink` and its use in `wt`/`switch-wt`

**Files:** Modify `home/.gitconfig` (alias block lines 14–24); Test `tests/git-test.sh`

**Interfaces:** Produces `git wtlink <worktree-dir>`; reads `git config --get-all wt.link`.

- [ ] Step 1: tests in `tests/git-test.sh`:
  - `test_wt_links_local_files`: in `proj`, create `devenv.local`, `.envrc` (`export WT_A=1`), `sub/x.local`; `git config --add wt.link` each plus `missing.local`. `git wt feat-l`. Assert each of the three is a symlink in `$HOME/proj-feat-l` pointing to `$HOME/proj/<path>`; `missing.local` absent; output contains `skip missing.local`.
  - `test_wt_link_keeps_existing`: commit a tracked `devenv.local` (content `tracked`), make it local-modified `local`, list it in `wt.link`; `git wt feat-k`; assert worktree file is not a symlink and reads `tracked`.
  - `test_swt_links_local_files`: `git branch other`; `git swt other`; assert `devenv.local` symlink in `$HOME/proj-other`.
  - `test_wt_direnv_allow` (skip if no `direnv`): after `git wt feat-d` with `.envrc` linked, `direnv exec "$HOME/proj-feat-d" printenv WT_A` prints `1`.
- [ ] Step 2: `tests/git-test.sh` → new tests FAIL (no symlinks).
- [ ] Step 3: add `wtlink` alias; call `git wtlink "$dir"` in `wt` and `switch-wt` after `worktree add`, before `echo "$dir"`. Status lines to stderr so `gwt`'s `tail -1` still gets the path.
- [ ] Step 4: `tests/git-test.sh` → all PASS; `tests/run.sh` green.

### Task 2: `wtrm` deletes the session

**Files:** Modify `home/.gitconfig` (`wtrm`); Test `tests/git-test.sh`

- [ ] Step 1: tests with a `zellij` stub in `$HOME/stub` on `PATH` that appends `$*` to `$HOME/zellij.log`:
  - `test_wtrm_deletes_session`: `git wt feat-z; git wtrm feat-z`; log contains `delete-session --force proj-feat-z`.
  - `test_wtrm_dirty_keeps_session`: `git wt feat-q`, add an untracked-and-modified tracked change in it, `git wtrm feat-q` fails; log has no `delete-session`.
- [ ] Step 2: run → FAIL.
- [ ] Step 3: in `wtrm`, capture `d=$(git wtpath "$1")`, remove, then `command -v zellij >/dev/null && zellij delete-session --force "$(basename "$d")" >/dev/null 2>&1 || true`.
- [ ] Step 4: run → PASS; suite green.

### Task 3: layout `dev` and `zj`

**Files:** Create `home/.config/zellij/layouts/dev.kdl`; Modify `home/.zsh/functions.zsh`; Test `tests/zsh-test.sh`, `tests/configs-test.sh`

- [ ] Step 1: tests:
  - configs: `dev.kdl` exists, contains `command="claude"`, `command="lazygit"`, two `size="25%"`, one `size="50%"`, `focus=true` on the claude pane.
  - zsh (zellij stub; `list-sessions` prints `$STUB_SESSIONS`): in a repo worktree `proj`:
    - no session, `ZELLIJ` unset → log `-s proj -n dev`, run from `$HOME/proj` (stub logs `$PWD`).
    - `STUB_SESSIONS=proj` → log `attach proj`.
    - `ZELLIJ=0` → log `action new-tab --layout dev --cwd $HOME/proj --name proj`.
    - outside git in `$HOME/plain` → session `plain`.
- [ ] Step 2: run → FAIL.
- [ ] Step 3: write `dev.kdl` (default tab bar/status bar template + one tab, vertical split 50/25/25) and `zj()`.
- [ ] Step 4: run → PASS; suite green; `install.sh --check` clean after `install.sh` links the layout.

### Task 4: trial on this machine

- [ ] Run `./install.sh` (links `layouts/dev.kdl`).
- [ ] Set `wt.link` in one Snowflake repo for `devenv.local` and `.envrc`; user runs `gwt <branch> && zj`, checks layout, direnv, `git wtrm`.
- [ ] Update `## Status` in the spec; commit only on user's go.
