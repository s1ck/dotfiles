# Dotfiles Rework Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Turn the macOS-era fork into a Linux-only dotfiles repo that holds exactly what is used, installs a fresh Pop!_OS box with `setup.sh` + `install.sh`, and cannot drift (per-file symlinks).

**Architecture:** `home/` mirrors `$HOME`; `install.sh` symlinks every file under it (never directories). `setup.sh` installs the toolchain idempotently. Machine/work specifics live in untracked local files (`~/.zsh_extra`, `~/.gitconfig.local`, `~/.ssh/config.local`). Plain zsh replaces oh-my-zsh.

**Tech Stack:** bash (scripts, tests), zsh 5.9, git, TOML/KDL/JSON configs.

**Spec:** `docs/superpowers/specs/2026-12-20-dotfiles-rework-design.md`

## Status

- Done: Tasks 1–7 (repo side, tests green), 2026-12-20. Rulings in the execution ledger are listed in the final report.
- Done: final branch review; its fixes committed (copy/ tree for ssh config + COSMIC, setup.sh hardening, terminal title).
- Done: Task 8 — this machine switched (setup sections, local files, install.sh, atuin import of 10k entries, verification, cleanup A–E). User still runs `sudo apt purge glow fzf`; `*.bak` files kept ~1 week. settings.json symlink survived `/model` (file was not rewritten, so not conclusive).
- Done: Task 9 — `main` is the only branch and the GitHub default; `upstream` remote removed.
- Next: follow-ups in the spec (zellij/worktree workflow, mise, Ghostty), tried on this machine first.
- Open: none (work names scrubbed from history before the first push; `tests/configs-test.sh` checks tracked files against an untracked `.private-patterns`).

## Global Constraints

- Linux (Pop!_OS, COSMIC, Wayland) only; no macOS code paths.
- Work in place on `s1ck-linux` in `/home/s1ck/Devel/dotfiles` (no worktree: links must point at this checkout).
- Nothing user- or work-specific in tracked files: no name/email, no `<work-key>`, no `<private-host>`, no gcloud/node paths, no `<project-alias>`, no work gh aliases (they go into `*.example` files only as commented placeholders or into local files).
- Never symlink a directory into the repo.
- Commits: short imperative subject, no AI attribution. **Ask the user before the first commit** whether per-task commits are OK; never push without asking.
- Tasks 1–7 must not modify anything outside the repo (tests use a temp `$HOME`). Tasks 8–9 change this machine / GitHub and run interactively with the user.
- Keep the spec's and this plan's `## Status` current after each task.

## Review Focus

1. Re-running `install.sh` when everything is already linked → no changes, no new `.bak` files. (Task 2 test `idempotent`.)
2. A target that is a real file with different content (this machine's drifted `~/.zshrc`) → moved to `<file>.bak`, never deleted. (Task 2 test `backs_up_real_file`.)
3. A repo whose `origin/HEAD` is not set (fresh clone via some tools) → `git wt` sets it and still works. (Task 4 test `wt_without_origin_head`.)
4. Interactive zsh start with none of the optional tools installed (fresh box before `setup.sh` finishes) → shell starts without errors. (Task 3 test `starts_without_tools`.)
5. `~/.ssh/config` symlink to a group-writable repo file → ssh refuses it; `install.sh` must chmod 0644. (Task 2 test `ssh_config_mode`.)

---

## File Structure

```
home/.zshenv                         cargo env, PATH
home/.zshrc                          options, completion, keys, history, exports, integrations
home/.zsh/aliases.zsh                pruned aliases
home/.zsh/functions.zsh              pruned functions + hx-update
home/.zsh_extra.example              template for ~/.zsh_extra (copied once, never linked)
home/.gitconfig                      aliases, settings, [include] ~/.gitconfig.local
home/.config/git/ignore              global ignore (was ~/.gitignore + live ~/.config/git/ignore)
home/.ssh/config.local.example       template (github.com block with placeholder key)
home/.ideavimrc
home/.config/helix/{config.toml,languages.toml,themes/*.toml}
home/.config/starship.toml
home/.config/zellij/config.kdl
home/.config/alacritty/alacritty.toml
home/.config/atuin/config.toml
home/.config/topgrade.toml
home/.claude/{CLAUDE.md,settings.json,output-styles/*.md,skills/{bench,pr-review,recheck}/SKILL.md}
copy/                                mirrors $HOME, copied 0644 (final review): .ssh/config, COSMIC shortcuts
install.sh
setup.sh
tests/lib.sh                         assert helpers + temp HOME
tests/install-test.sh
tests/zsh-test.sh
tests/git-test.sh
tests/configs-test.sh
tests/run.sh                         runs all tests
README.md, LICENSE-MIT.txt, docs/superpowers/...
```

Decision beyond the spec (flag to the user at handoff): the old global ignore starts with `.*` ("completely ignore dotfiles"), which hides every new dotfile (`.github/`, `.envrc`, …) in **every** repo. The new `home/.config/git/ignore` drops `.*`. It moves to git's XDG default path, so `core.excludesfile`/`core.attributesfile` are removed from `.gitconfig`, and no `.gitignore`/`.gitattributes` sits under `home/` acting on this repo.

---

### Task 1: Restructure the tree

**Files:**
- Move (git mv) kept files into `home/` per File Structure; `.config/git/ignore` ← repo `.gitignore`; `.config/git/attributes` ← repo `.gitattributes`; `.claude/` → `home/.claude/`.
- Delete: everything in spec § Deleted, plus `.config/gh/config.yml`, `.ssh/config` (rewritten in Task 5), `bin/` entirely.
- Create: `tests/lib.sh`, `tests/run.sh`, `tests/configs-test.sh` (layout part).
- Create: repo-root `.gitignore` with only `*.bak` and `.direnv/`.

**Interfaces:**
- Produces: `tests/lib.sh` with `assert_eq <expected> <actual> <msg>`, `assert_true <msg> <cmd...>`, `assert_false <msg> <cmd...>`, `mk_home` (exports `HOME` = fresh `mktemp -d`, registers cleanup), `finish` (prints pass/fail count, exits non-zero on failure). Each test file sources it and defines `test_*` functions; `run_tests` calls every `test_*` in the file.
- Produces: `tests/run.sh` runs every `tests/*-test.sh`, exits non-zero if any fails.

- [ ] **Step 1: Write `tests/lib.sh`, `tests/run.sh`, and `tests/configs-test.sh` with `test_layout`**

```bash
test_layout() {
  for f in .vimrc .tmux.conf bootstrap.sh brew.sh cargo-setup.sh .macos .osx bin .zsh_profile .fzf.zsh .config/htop .config/karabiner; do
    assert_false "$f removed" test -e "$REPO/$f"
  done
  for f in home/.config/helix/config.toml home/.ideavimrc home/.config/starship.toml \
           home/.claude/CLAUDE.md home/.claude/settings.json home/.config/git/ignore home/.config/git/attributes; do
    assert_true "$f present" test -f "$REPO/$f"
  done
  assert_eq "" "$(git -C "$REPO" ls-files | grep -E '(^|/)\.DS_Store$|^\.claude/')" "no stray tracked files"
}
```

- [ ] **Step 2: Run `tests/run.sh`** — Expected: FAIL on `test_layout`.
- [ ] **Step 3: `git mv` / `git rm` per Files above.** Live-only files are added in Task 5, not here.
- [ ] **Step 4: Run `tests/run.sh`** — Expected: PASS.
- [ ] **Step 5: Commit** (after user OK): `Move kept dotfiles under home/ and drop dead ones` (split into a "drop" and a "move" commit if the diff reads better).

### Task 2: install.sh

**Files:** Create `install.sh`, `tests/install-test.sh`.

**Interfaces:**
- Consumes: `tests/lib.sh`.
- Produces: `install.sh [--check]`, run from anywhere; repo root = script dir. Env `HOME` decides the target (tests rely on that).
  - Default: for each regular file `f` under `home/` (relative path `p`):
    - `p` ends in `.example` → copy to `~/${p%.example}` only if that does not exist; never link.
    - target is our link → skip; target is a real file or foreign link → `mv` to `<target>.bak` (if `.bak` exists, `.bak.<epoch>`), then `ln -s "$REPO/home/$p" "$HOME/$p"`; `mkdir -p` parents.
  - Copies `cosmic/*` to `~/.config/cosmic/com.system76.CosmicSettings.Shortcuts/v1/` when content differs (backup as above).
  - `chmod 0644 "$REPO/home/.ssh/config"`; `chmod 0700 ~/.ssh`.
  - Prints one line per change (`linked`, `backed up`, `copied`); nothing when no-op.
  - `--check`: changes nothing; prints `missing|real file|wrong link <path>` per bad target; exit 1 if any.

- [ ] **Step 1: Write tests** in `tests/install-test.sh`, each with `mk_home`:
  - `test_links_every_file`: after run, `readlink ~/.zshrc` = `$REPO/home/.zshrc`; `~/.config/helix` is a directory, not a link; count of links under `~` = count of non-example files under `home/`.
  - `test_idempotent`: second run prints nothing and creates no `*.bak`.
  - `test_backs_up_real_file`: pre-create `~/.zshrc` with `old`; after run `~/.zshrc.bak` contains `old` and `~/.zshrc` is our link.
  - `test_example_copied_once`: `~/.zsh_extra` created from example; edit it; rerun; edit survives; `~/.zsh_extra` is not a link.
  - `test_cosmic_copied`: `custom` exists under the COSMIC path as a regular file equal to `cosmic/custom`.
  - `test_ssh_config_mode`: `stat -c %a "$REPO/home/.ssh/config"` = `644`, `~/.ssh` = `700`.
  - `test_check`: clean after install → exit 0; replace `~/.zshrc` link by a copy → `--check` prints `real file .zshrc`, exit 1, file untouched.
- [ ] **Step 2: Run `tests/run.sh`** — Expected: FAIL (install.sh missing). Tests needing files from Task 5 (`cosmic/`, `.ssh/config`) create placeholders only if absent — or mark those two tests to run after Task 5; note which.
- [ ] **Step 3: Implement `install.sh`** (`set -euo pipefail`, `find home -type f`, no external deps beyond coreutils).
- [ ] **Step 4: Run `tests/run.sh`** — Expected: PASS.
- [ ] **Step 5: Commit**: `Add install.sh linking home/ per file`.

### Task 3: Zsh without oh-my-zsh

**Files:** Create `home/.zshenv`, `home/.zshrc`, `home/.zsh/aliases.zsh`, `home/.zsh/functions.zsh`, `home/.zsh_extra.example`, `tests/zsh-test.sh`. Delete old `.zsh_*` (already gone from Task 1 if moved; contents are the source here — read them from `git show HEAD~:...` or the live `~` files).

**Interfaces:**
- Consumes: `install.sh` (tests install into temp HOME then start `zsh -i`).
- Produces: functions `hx-update`, `md`, `cdgitroot`, `targz`, `fs`, `jdk`, `git-delete-merged`, `git-delete-merged-force`, `_wt_branches`, `gwt`, `gswt`, `_fzf_complete_gswt`, `fzf_log` in `~/.zsh/functions.zsh` (git alias `sl` in Task 4 sources this path).

Content per spec § Zsh, with these exact values: `HISTFILE=~/.zsh_history HISTSIZE=50000 SAVEHIST=50000`; `cdpath=($HOME $HOME/Devel $HOME/Devel/Java $HOME/Devel/Rust)`; `EDITOR=hx GIT_EDITOR=hx MANPAGER='less -X' PYTHONIOENCODING=UTF-8 FIGNORE=argo.lock VIRTUAL_ENV_DISABLE_PROMPT=1 SDKMAN_DIR=$HOME/.sdkman`; `FZF_DEFAULT_COMMAND='rg --files --hidden --follow 2> /dev/null'`. Integration order in `.zshrc`: options → completion (`fpath=(~/.zsh/completions ~/.zsh/gradle-completion $fpath)`, then `compinit`) → keys → exports → starship → fzf → atuin (`--disable-up-arrow`) → zoxide → direnv → sdkman → `~/.zsh/*.zsh` → `~/.zsh_extra`. Every integration guarded by `(( $+commands[x] ))` / `[[ -s file ]]`. `.zshenv`: `[[ -s ~/.cargo/env ]] && . ~/.cargo/env`; prepend `~/.local/bin` and `~/bin` (`typeset -U path`). `cb` = `wl-copy`. `hx-update`: `git -C ~/Devel/Rust/helix pull --ff-only && cargo install --path ~/Devel/Rust/helix/helix-term --locked && hx --grammar fetch && hx --grammar build`. `.zsh_extra.example`: commented sections for gcloud, node path, `ASYNC_PROFILER_DIR`, `FLAMEGRAPH_DIR`, a project alias example, and `gh alias set` placeholders — no real work values.

- [ ] **Step 1: Write tests** in `tests/zsh-test.sh` (`mk_home`, run `install.sh`, then `out=$(zsh -i -c '<probe>' 2>&1)`):
  - `test_syntax`: `zsh -n` on `.zshenv`, `.zshrc`, both `.zsh/*.zsh` → exit 0.
  - `test_starts_without_tools`: `PATH=/usr/bin:/bin zsh -i -c exit 2>&1` → empty output.
  - `test_options`: probe `setopt` → contains `sharehistory`, `autocd`, `autopushd`; does not contain `correct`.
  - `test_keys`: probe `bindkey '^[[A'` → `up-line-or-beginning-search`; `bindkey '^X^E'` → `edit-command-line`.
  - `test_aliases`: probe `alias` → has `g=git`, `c=cargo`, `gw=./gradlew`, `cb=wl-copy`; lacks `catsay`, `cataas`, `pdf`, `rshell`, `htop`, `localip`, `ctrlc`, `dt`.
  - `test_functions`: probe `whence -w md gwt gswt hx-update` → all `function`; `whence -w server s e` → none.
  - `test_no_omz`: `grep -r oh-my-zsh home/` → no match.
- [ ] **Step 2: Run `tests/run.sh`** — Expected: FAIL.
- [ ] **Step 3: Write the five files.**
- [ ] **Step 4: Run `tests/run.sh`** — Expected: PASS. Also run once with real `PATH` (`zsh -i -c exit` in temp HOME) → no output.
- [ ] **Step 5: Commit**: `Replace oh-my-zsh with a plain zshrc`, `Prune aliases and functions` (two commits).

### Task 4: Git config

**Files:** Modify `home/.gitconfig`; create `tests/git-test.sh`.

**Interfaces:**
- Consumes: `~/.zsh/functions.zsh` path (alias `sl`).
- Produces: alias `defbranch` = prints remote default branch name (`main`/`master`), running `git remote set-head origin -a >/dev/null` first if `refs/remotes/origin/HEAD` is missing. `wt`, `wtrm`, `up`, `remaster` use it instead of `master`.

Changes per spec § Git: merge live `~/.gitconfig` (adds `lb`); remove `dad`, `very`, `copr`; `ls` uses `fzf` instead of `pick`; `sl` sources `$HOME/.zsh/functions.zsh`; remove `trustctime`, `precomposeunicode`, `excludesfile`, `attributesfile`; remove `git://` URL rewrites, keep `gh:`/`gst:` ssh ones; remove `[user]`; add `[include] path = ~/.gitconfig.local` at the end. Also update `home/.claude/CLAUDE.md`: "`git wt <branch>` (off origin/master)" → "`git wt <branch>` (off the remote default branch)".

- [ ] **Step 1: Write tests** (`mk_home`, install, `git config --global` only via the linked file; set `GIT_CONFIG_NOSYSTEM=1`; identity via `~/.gitconfig.local` written by the test):
  - `test_wt_main` / `test_wt_master`: bare origin with default branch `main` (resp. `master`), clone, `git wt feat-x` → worktree `<clone>-feat-x` exists, its `HEAD` = `origin/main` (resp. `origin/master`) commit; `git wtrm feat-x` removes it and deletes the merged branch.
  - `test_wt_without_origin_head`: clone, `git symbolic-ref -d refs/remotes/origin/HEAD`, `git wt feat-y` succeeds.
  - `test_no_identity_in_repo`: `git config -f home/.gitconfig --get user.email` → empty; `git config --get include.path` → `~/.gitconfig.local`.
  - `test_removed_aliases`: `git config -f home/.gitconfig --get alias.dad`, `alias.very`, `alias.copr` → empty; `alias.lb` → non-empty.
  - `test_claude_md_wording`: `grep -c 'origin/master' home/.claude/CLAUDE.md` → 0.
- [ ] **Step 2: Run** — Expected: FAIL.
- [ ] **Step 3: Edit `home/.gitconfig` and `home/.claude/CLAUDE.md`.**
- [ ] **Step 4: Run** — Expected: PASS.
- [ ] **Step 5: Commit**: `Make worktree aliases follow origin/HEAD`, `Move git identity to an untracked include`.

### Task 5: Other configs

**Files:**
- Copy live → repo: `~/.config/helix/{config.toml,languages.toml,themes/*.toml}` (not `*.tmp`, not `runtime`), `~/.ideavimrc`, `~/.config/zellij/config.kdl`, `~/.config/alacritty/alacritty.toml`, `~/.config/topgrade.toml`, live `~/.config/git/ignore` line merged into `home/.config/git/ignore`, COSMIC `v1/{system_actions,custom}` → `cosmic/`.
- Edit: alacritty adds `[selection]\nsave_to_clipboard = true`; topgrade reduced to `[misc]\ndisable = ["containers", "gcloud"]`; `home/.config/git/ignore` pruned (drop `.*`, macOS/IDE noise; keep `**/.claude/settings.local.json`, `*.orig`, `*.rej`, `*.swp`, `*~`, `.direnv/`).
- Create: `home/.config/atuin/config.toml` (non-defaults only: `update_check = false`, `style = "compact"`, `inline_height = 20`, `enter_accept = false` — implementer verifies key names against the installed atuin's default config, drops any that equal defaults); `home/.ssh/config` = `ServerAliveInterval 30` then `Include ~/.ssh/config.local` placed **before** any `Host` (ssh: options before first match apply globally — `Include` at the top); `home/.ssh/config.local.example` with a `Host github.com` block using `IdentityFile ~/.ssh/<your-key>` + `IdentitiesOnly yes`.
- Edit `home/.claude/settings.json`: remove the whole `hooks` key (herdr).

- [ ] **Step 1: Write tests** in `tests/configs-test.sh`:
  - `test_toml_parses`: `python3 -c 'import tomllib,sys;tomllib.load(open(sys.argv[1],"rb"))'` for every `*.toml` under `home/`.
  - `test_settings_json`: `python3 -m json.tool home/.claude/settings.json` ok; `jq -e 'has("hooks")|not'`.
  - `test_alacritty_clipboard`: tomllib → `selection.save_to_clipboard is True`.
  - `test_ssh_config`: `ssh -G -F home/.ssh/config github.com` exit 0 and prints `serveraliveinterval 30`.
  - `test_no_private_data`: `git grep -nIE 'herdr' -- home cosmic install.sh setup.sh` → no match.
  - `test_global_ignore`: `grep -qx '\.\*' home/.config/git/ignore` → false.
- [ ] **Step 2: Run** — Expected: FAIL.
- [ ] **Step 3: Copy and edit files as listed.**
- [ ] **Step 4: Run `tests/run.sh`** (incl. the Task 2 tests deferred to here) — Expected: PASS.
- [ ] **Step 5: Commit**: `Pull live helix, zellij, alacritty, ideavim configs`, `Add atuin, ssh and COSMIC configs`, `Drop herdr hook from Claude settings`.

### Task 6: setup.sh

**Files:** Create `setup.sh`; extend `tests/configs-test.sh`.

**Interfaces:**
- Produces: `setup.sh` — idempotent, `set -euo pipefail`, one function per section (`apt_packages`, `fzf_release`, `rust`, `cargo_tools`, `helix`, `uv_tools`, `sdkman`, `binaries`, `claude_code`, `completions`, `gh_settings`, `login_shell`), `main` calls them in spec order; `setup.sh <section>...` runs only those. Each section skips work already done (`command -v`, `cargo install --list`, `uv tool list`, dir exists). Prints `== <section>` headers.

Exact lists from spec § setup.sh (apt: add `shellcheck`; cargo: `action-validator bacon bat cargo-update du-dust eza difftastic git-delta git-interactive-rebase-tool just mdcat ripgrep ripunzip rustfilt samply starship taplo-cli tokei topgrade xh zellij jdkman atuin zoxide hyperfine`). Installer flags: rustup `-y --no-modify-path`; uv `INSTALLER_NO_MODIFY_PATH=1`; sdkman `curl -s "https://get.sdkman.io?rcupdate=false" | bash`. fzf: latest `linux_amd64` tarball from GitHub releases → `~/.local/bin/fzf`. lazygit/lazydocker: latest release tarballs → `~/.local/bin`. Claude Code: official installer; then `claude plugin install superpowers@claude-plugins-official` and `rust-analyzer-lsp@claude-plugins-official` (verify exact subcommand with `claude plugin --help`; skip if already installed). Completions → `~/.zsh/completions/_just`, `_rustup`, `_cargo` (`rustup completions zsh cargo`); `git clone https://github.com/gradle/gradle-completion ~/.zsh/gradle-completion` if absent. Helix per spec (clone via https if no ssh key yet). `login_shell`: `chsh -s "$(command -v zsh)"` only if `$SHELL` differs.

- [ ] **Step 1: Write tests**: `test_setup_lint`: `bash -n setup.sh install.sh`; `shellcheck setup.sh install.sh tests/*.sh` if `shellcheck` is installed (else print skip). `test_setup_sections`: `bash -c 'source setup.sh --source-only; declare -F'` lists all section functions (support `--source-only` to define without running).
- [ ] **Step 2: Run** — Expected: FAIL.
- [ ] **Step 3: Implement `setup.sh`.**
- [ ] **Step 4: Run tests** — Expected: PASS. Do **not** execute sections here; that is Task 8.
- [ ] **Step 5: Commit**: `Add setup.sh for a fresh Pop!_OS machine`.

### Task 7: README and docs

**Files:** Rewrite `README.md`; update spec layout block (remove `gh/config.yml`, `htop?`; add `atuin`, `.ssh/config.local.example`, `.config/git/attributes`) and both `## Status` sections.

README sections, in order: what this is (one paragraph: Pop!_OS, zsh, helix, zellij, alacritty, Claude Code); fresh machine (clone to `~/Devel/dotfiles` → `./setup.sh` → `./install.sh` → fill `~/.gitconfig.local` (show the 3-line `[user]` block), `~/.ssh/config.local`, `~/.zsh_extra` → `atuin import zsh` → log out/in); editing (files are symlinks, edit either side, `./install.sh --check` after tool updates, `./tests/run.sh`); local files table; GUI checklist (JetBrains Toolbox, 1Password, Slack, browsers, Spotify, Docker, aws-cli, gcloud); Claude Code (what is tracked under `home/.claude`, plugins installed by `setup.sh`); credits line (forked from mathiasbynens via knutwalker).

- [ ] **Step 1: Write README; update spec.**
- [ ] **Step 2: Verify**: `tests/run.sh` PASS; every command in README exists in the repo (`grep -o '\./[a-z-]*\.sh' README.md | sort -u` all present).
- [ ] **Step 3: Commit**: `Rewrite README for the Linux setup`.

### Task 8: Switch this machine (interactive, with the user)

Follow spec § Switching this machine. Keep a second terminal with the old shell open.

- [ ] **Step 0:** `pipx uninstall snowflake-cli` (else `uv tool install snowflake-cli` aborts setup.sh).
- [ ] **Step 1:** Show the user the planned `setup.sh` actions (`setup.sh` sections, what is already present); run `./setup.sh` after OK (sudo prompts are the user's). Expected: only missing items installed (atuin, zoxide, hyperfine, tokei, wl-clipboard, shellcheck, fzf release, completions, gradle-completion, gh settings).
- [ ] **Step 2:** Create `~/.gitconfig.local` (identity from current `git config user.*`), `~/.ssh/config.local` (live `github.com` + `<private-host>` blocks), and fill `~/.zsh_extra` from the current one minus the `git config --global` lines plus gcloud/node/profiler/`<project-alias>`/work gh aliases. Do this **before** `install.sh` so the new shell is complete.
- [ ] **Step 3:** `./install.sh`; review the `backed up` lines with the user.
- [ ] **Step 4:** `atuin import zsh`.
- [ ] **Step 5: Verify** in a new alacritty window: no startup errors; `<Tab>` completion for `just`, `cargo`, `./gradlew`; Ctrl+R atuin; Up prefix search; Ctrl+T fzf; `z <dir>`; starship; direnv in a repo with `.envrc`; `sdk version`; `echo hi | cb` then paste; select a URL in alacritty and paste with Ctrl+V; `git wt tmp-test` in a `main` repo and a `master` repo, then `git wtrm`; `ssh -T git@github.com`; `./install.sh --check` exit 0.
- [ ] **Step 6: Claude Code symlink check:** in Claude Code run `/model`, then `./install.sh --check`. If `settings.json` became a real file: switch it to copy-on-install (handled like `cosmic/`) and document copy-back in README; re-run tests.
- [ ] **Step 7:** Present the cleanup list (spec step 6) and run it after the user confirms each group.
- [ ] **Step 8:** Update Status; commit any fixes found.

### Task 9: Branches and remotes (confirm with the user first)

- [ ] **Step 1:** Show the exact commands; after OK: `git branch -m s1ck-linux main && git push -u origin main`; `gh repo edit --default-branch main`; `git push origin --delete s1ck-macos master knutwalker custom_old vim-cursor-restore s1ck-linux`; `git branch -D s1ck-macos`; `git remote remove upstream`; `git remote set-head origin -a`.
- [ ] **Step 2: Verify:** `git branch -a` shows only `main` and `origin/main`; `gh repo view --json defaultBranchRef -q .defaultBranchRef.name` = `main`.
- [ ] **Step 3:** Final Status update in spec and plan (Done / Follow-ups).
