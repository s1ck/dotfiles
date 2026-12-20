# Dotfiles rework — design

## Status

- Done: design approved; repo rework implemented on `s1ck-linux` (plan Tasks 1–7, 2026-12-20).
- Done: this machine switched (plan Task 8).
- Done: branches cleaned up; `main` is the default (plan Task 9). Rework complete.
- Next: § Follow-ups.
- Open: none.

## Intent

A new Pop!_OS machine is coming. The repo is a fork of mathiasbynens →
knutwalker dotfiles, macOS-centric, mostly unused, and drifted from the live
config on the current Linux machine (bootstrap copies files with rsync, so
edits made in `~` never flowed back). Goal: a Linux-only repo that contains
exactly what is used on the current machine, sets up a fresh Pop!_OS box in
two commands, and cannot drift again.

## Goals

- Linux (Pop!_OS, COSMIC) only. No macOS code paths.
- Repo holds only configs and tools that are actually used.
- One `setup.sh` installs the terminal toolchain; one `install.sh` links configs.
- Editing a config in `~` edits the repo (symlinks).
- README describes this setup, not the upstream forks.

## Non-goals

- GUI apps (JetBrains Toolbox, 1Password, Slack, browsers, Spotify, Docker,
  aws-cli, gcloud). README lists them as a manual checklist.
- Desktop config beyond the three COSMIC shortcut overrides.
- Templating / multi-machine variants (no chezmoi, no stow).

## Anti-goals

- Publishing secrets or machine/work specifics: the repo is public. Identity,
  work paths, private ssh hosts live in untracked local files.
- Directory symlinks into the repo: tools write logs, sockets, sessions and
  memory into their config dirs, which would land in git.
- Shell startup depending on a framework (oh-my-zsh is removed).

## Approaches considered

| Approach | Trade-off | Decision |
|---|---|---|
| Plain `install.sh`, per-file symlinks from `home/` | No dependency, tree is the manifest | **Picked** |
| GNU stow (`--no-folding`) | Same result, extra package, less control over backups | Rejected |
| chezmoi | Templates/per-OS logic not needed for one OS | Rejected |
| Keep rsync copy | Root cause of the drift | Rejected |

## Repository layout

```
home/                 mirrors $HOME; every file here is symlinked into ~
  .zshenv .zshrc .zsh/{aliases,functions}.zsh .zsh_extra.example
  .gitconfig .config/git/ignore
  .ssh/config.local.example
  .ideavimrc
  .config/{helix,starship.toml,zellij,alacritty,atuin,topgrade.toml}
  .claude/{CLAUDE.md,settings.json,output-styles/,skills/{bench,pr-review,recheck}}
copy/                 mirrors $HOME, copied (mode 0644) instead of linked:
  .ssh/config                                   (ssh rejects group-writable configs; git may leave the repo file 0664)
  .config/cosmic/com.system76.CosmicSettings.Shortcuts/v1/{system_actions,custom}  (COSMIC rewrites its files)
setup.sh              installs tools (idempotent)
install.sh            links home/ into ~ (idempotent), --check mode
README.md LICENSE-MIT.txt
docs/superpowers/specs/…  this doc
```

`.zsh_extra.example` is linked as an example only; the real `~/.zsh_extra`
is never in the repo. (`install.sh` must skip `*.example` or copy it only if
the target does not exist — builder's call.)

## install.sh

- For every file under `home/`: `mkdir -p` the parent in `~`, then `ln -sfn`
  to the absolute repo path. Never link directories.
- If the target is a real file (not our link), move it to `<file>.bak`
  first. Re-running is a no-op.
- `--check`: list targets that are missing, point elsewhere, or have become
  real files (some tools replace a symlink when saving).
- Copies `cosmic/*` into place (only if different).
- No `git pull`, no sourcing of shell files.

## setup.sh

Idempotent; skips what is installed. Order:

1. apt: `zsh direnv btop xclip xsel wl-clipboard alacritty fd-find jq gh build-essential
   pkg-config libssl-dev curl git` (fzf is **not** from apt: Pop ships
   0.44; install the latest GitHub release binary into `~/.local/bin`) (gh via GitHub's apt repo if Pop's is
   stale — builder's call). `chsh -s /usr/bin/zsh`. `~/.local/bin/fd` →
   `fdfind`.
2. rustup (stable + nightly; components: clippy rust-analyzer rustfmt rust-src
   llvm-tools-preview; nightly: clippy rustfmt rust-src miri).
3. `cargo install`: action-validator bacon bat cargo-update du-dust eza
   difftastic git-delta git-interactive-rebase-tool just mdcat ripgrep
   ripunzip rustfilt samply starship taplo-cli tokei topgrade xh zellij jdkman
   atuin zoxide hyperfine.
   helix tracks **master**, as on this machine: clone
   `git@github.com:helix-editor/helix.git` to `~/Devel/Rust/helix` (skip if
   present), `cargo install --path helix-term --locked`, link
   `~/.config/helix/runtime` → the clone's `runtime/`, `hx --grammar fetch &&
   hx --grammar build`. A `hx-update` function (functions.zsh) pulls master and
   repeats the build + grammar steps. topgrade does not touch helix (path
   installs are not tracked by cargo-update). On this machine the existing
   clone is reused as is.
4. uv (official installer), then `uv tool install`: snowflake-cli (`snow`), ty,
   py-spy.
5. sdkman (official installer). No tracked sdkman config (defaults).
   rustup, uv and sdkman run with their "don't modify shell profile" options
   so they never write into linked repo files; `.zshenv`/`.zshrc` already do
   what they would add.
6. Curl/binary installers: Claude Code, lazygit, lazydocker.
7. Claude Code plugins: install the plugins enabled in `settings.json`
   (`superpowers`, `rust-analyzer-lsp` from `claude-plugins-official`) via
   `claude plugin …`.
8. Completions into `~/.zsh/completions`: `just --completions zsh`,
   `rustup completions zsh` (rustup + cargo), others as available.
   gradle: clone `gradle/gradle-completion` (it came from oh-my-zsh before).
9. gh: `gh config set git_protocol https`, `gh alias set co 'pr checkout'`
   (gh rewrites `config.yml`, so it is not tracked).

Dropped vs. this machine: cargo-edit, cargo-watch, cargo-nextest, loc,
rustlings, presenterm, git-coprs (`gh co` covers it; git alias `copr` goes too),
glow (+ its config), herdr (+ its config and hook).
`cargo-setup.sh` and `brew.sh` are deleted.

## Zsh

oh-my-zsh is removed. Behaviour to reproduce by hand (what OMZ lib gave):

- completion: `compinit` after `fpath+=~/.zsh/completions`; menu select,
  case-insensitive matching, colored lists.
- history: `HISTSIZE=50000 SAVEHIST=50000`, `share_history
  extended_history hist_ignore_dups hist_ignore_space hist_expire_dups_first
  hist_verify`.
- keys: Up/Down `up/down-line-or-beginning-search`, `^X^E`
  `edit-command-line`, Home/End/Delete/Ctrl-arrows.
- dirs: `auto_cd auto_pushd pushd_ignore_dups pushd_minus`, `cdpath=($HOME
  $HOME/Devel $HOME/Devel/Java $HOME/Devel/Rust)`.
- misc: `interactive_comments no_flow_control complete_in_word
  always_to_end long_list_jobs`.
- **No** `correct`/`correctall`.
- history search: atuin, local only (no sync). `eval "$(atuin init zsh
  --disable-up-arrow)"` after the fzf integration, so Ctrl+R is atuin's and
  Up keeps the prefix search above; fzf keeps Ctrl+T / Alt+C. The zsh history
  options stay as fallback. One-off `atuin import zsh` on each machine (README
  + this machine's switch). Config `~/.config/atuin/config.toml` is tracked
  (only non-defaults; atuin does not rewrite it); its data in
  `~/.local/share/atuin` is not.
- terminal title: starship or a small precmd hook (builder's call).

Files:

- `.zshenv`: source `~/.cargo/env`; PATH adds `~/.local/bin`, `~/bin`.
- `.zshrc`: options above; exports (EDITOR/GIT_EDITOR=hx, MANPAGER, PYTHONIOENCODING,
  `FZF_DEFAULT_COMMAND`/`FZF_CTRL_T_COMMAND` with rg, SDKMAN_DIR, FIGNORE,
  `VIRTUAL_ENV_DISABLE_PROMPT=1`); integrations: starship, fzf
  (`source <(fzf --zsh)`), zoxide (`zoxide init zsh`, `z`/`zi`; `cd` stays
  plain), direnv, sdkman; sources `~/.zsh/*.zsh` then `~/.zsh_extra`.
- `.zsh/aliases.zsh`, `.zsh/functions.zsh`: pruned (below).
- `~/.zsh_extra` (local, untracked; example in repo): gcloud path +
  completion, `~/Devel/node/bin`, `ASYNC_PROFILER_DIR`, `FLAMEGRAPH_DIR`,
  `<project-alias>`. The current `git config --global user.*` lines are removed
  from it — with a symlinked `.gitconfig` they would rewrite the repo file.

### Alias/function pruning ("middle")

Delete broken, macOS-only, uninstalled-tool and novelty entries; keep the rest.

- Delete: `unalias md`, `server` (python2), `catsay`, `cataas`, `localip`, `ips`,
  `ctrlc` (pbcopy), md5sum/sha1sum fallbacks, `s` (subl), `e` (code),
  `rshell` (evcxr), `pdf` (zathura, unused since 2023), `htop` alias (btop is
  used), `dt` dir alias (Desktop).
- `cb`: `wl-copy` instead of `xclip` (COSMIC is Wayland).
- Keep: `h vi j jd lg ld cb g gg gs ga gc gac gca asd c cn` gradle aliases
  (`gradlew gw gr`), `ls l1 l0 l ll la cat grep fgrep egrep week myip hd
  cleanup reload path dl`, typo aliases; functions `md cdgitroot targz fs jdk
  git-delete-merged(-force) _wt_branches gwt gswt _fzf_complete_gswt fzf_log`.
- `git-delete-merged*`: `fzf-tmux` → `fzf` (tmux is gone).

## Git

- Merge live `~/.gitconfig` into the repo (adds `lb`).
- Keep all git aliases except `dad`, `very`. Fix the broken ones: `ls` (uses
  missing `pick` → fzf), `sl` (sources `~/.zsh_functions` → new path).
- Default branch: `wt`, `wtrm`, `up`, `remaster` stop hard-coding `master` and
  use the remote default branch (`git symbolic-ref --short
  refs/remotes/origin/HEAD`; if unset, `git remote set-head origin -a` first).
  `remain` stays as is. `home/.claude/CLAUDE.md` changes "off origin/master"
  to "off the remote default branch".
- Remove macOS-only core settings (`trustctime`, `precomposeunicode`).
- URL shorthands: drop the `git://` rewrites (GitHub disabled `git://`);
  keep `gh:`/`gst:` ssh shorthands.
- `[user]` block removed; `[include] path = ~/.gitconfig.local` (untracked)
  holds name/email. README says to create it.

## Other configs

| File | Source | Notes |
|---|---|---|
| helix config/languages/themes | live `~` | keep `gds.copyFullyQualifiedName` binding |
| `.ideavimrc` | live `~` | |
| starship.toml | repo (= live) | |
| zellij `config.kdl` | live `~` | drop `config.kdl.bak` |
| alacritty.toml | live `~` | add `[selection] save_to_clipboard = true` (selecting copies to the clipboard, not only to PRIMARY). Inside zellij its own copy-on-select via OSC 52 applies; Shift+drag uses alacritty's selection |
| atuin `config.toml` | new | non-defaults only |
| topgrade.toml | live `~` | reduce to non-defaults (`disable = ["containers","gcloud"]`) |
| gh `config.yml` | not tracked | set by `setup.sh`; work aliases (work-specific ones) go into `.zsh_extra.example` as `gh alias set` commands to run by hand |
| `.ssh/config` | new | only `Include ~/.ssh/config.local` + `ServerAliveInterval 30`. The `github.com` block (key `<work-key>`, `IdentitiesOnly yes`) and `<private-host>` move to `config.local`; README shows the github.com block. `install.sh` makes the repo file 0644 (ssh rejects group-writable configs) |
| `.config/git/ignore` | live `~` | |
| `.gitignore`, `.gitattributes` | repo | prune macOS/IDE noise as sensible |
| Claude Code | repo `.claude/` → `home/.claude/` | remove the herdr `SessionStart` hook from settings.json; `bin/claude-sync` deleted |
| COSMIC shortcuts | live `~` | copied, not linked |

htop: btop is used, htop is not installed → drop `.config/htop`.

## Deleted

`.vim/`, `.vimrc`, `.gvimrc`, `.tmux.conf`, `.screenrc`, `.gdbinit`,
`.hgignore`, `.curlrc`, `.wgetrc`, `.inputrc`, `.hushlogin`,
`.iterm2_user_vars`, `iTermDefaultProfile.json`, `.config/karabiner`,
`.macos`, `.osx`, `brew.sh`, `cargo-setup.sh`, `bootstrap.sh`,
`.cargo/config`, `.aws/config`, `.sdkman/etc/config`, `.fzf.zsh`,
`.zsh_profile`, `.zsh_path`, `.zsh_prompt`, `.zsh_exports`,
`.zsh_aliases`, `.zsh_functions`, `.editorconfig`,
`bin/{code,littlesnitch,amznlink.py,skim-tmux,git-vanity-hash,claude-sync}`,
`.config/htop`.

## Switching this machine

The rework is applied here first, before the new machine:

0. `pipx uninstall snowflake-cli` (the existing `snow` comes from pipx; `uv
   tool install` would refuse to overwrite it).
1. Run `setup.sh` here. It is idempotent, so it only adds what is missing:
   atuin, wl-clipboard, tokei, gradle-completion, the zsh completions, the gh
   settings.
2. Run `install.sh`; existing real files go to `*.bak`.
3. Create the local files from what is live now: `~/.gitconfig.local`
   (identity), `~/.ssh/config.local` (github.com + <private-host>), `~/.zsh_extra`
   (current contents minus the `git config --global` lines, plus the
   gcloud/node/profiler/`<project-alias>` bits).
4. `atuin import zsh`.
5. Verify in a new login shell: completions (just, cargo, gradle), Ctrl+R
   (atuin), Up (prefix search), Ctrl+T (fzf), starship, direnv, sdkman, `cb`,
   alacritty select-to-copy, `git wt` in a `main` and a `master` repo,
   `install.sh --check` clean.
6. Remove what was dropped — list it and confirm first: oh-my-zsh
   (`~/.oh-my-zsh`), `cargo uninstall` cargo-edit cargo-watch cargo-nextest
   loc rustlings presenterm, glow + `~/.config/glow`, herdr + `~/.config/herdr`
   + `~/.claude/hooks/herdr-agent-state.sh`, `~/.zsh_profile`, `~/.zsh_path`,
   `~/.zsh_prompt`, `~/.zsh_exports`, `~/.zsh_aliases`, `~/.zsh_functions`,
   `~/.fzf.zsh`, `~/.zshrc.backup`, apt `fzf` (replaced by the release
   binary), `cargo uninstall git-coprs`, `~/.config/zellij/config.kdl.bak`,
   the old `~/.gitignore` and `~/.gitattributes`.

## Follow-ups (not part of this rework)

Tried on this machine first; folded into the dotfiles only if they stick:

- zellij + worktree workflow: `zj` attaches/creates a session named after the
  repo/worktree with a Claude + hx + shell layout; `gwt` opens the new
  worktree straight into such a session.
- mise instead of sdkman + hand-installed node (check `.sdkmanrc` support
  for work repos first).
- Ghostty instead of alacritty.

## Git branches and remotes (last step, confirm before running)

- Rename `s1ck-linux` → `main`, push, set as GitHub default.
- Delete every other branch locally and on origin (`s1ck-macos`, `master`,
  `knutwalker`, `custom_old`, `vim-cursor-restore`, old `s1ck-linux`).
- Remove the `upstream` remote. Keep full history.

## README

Replace entirely: what this is (Pop!_OS, zsh, helix, zellij, alacritty),
fresh-machine steps (clone → `setup.sh` → `install.sh` → create
`~/.gitconfig.local`, `~/.zsh_extra`, `~/.ssh/config.local` → `chsh` →
GUI checklist), how editing works (files are symlinks; `install.sh --check`
after tool updates), what is deliberately local, Claude Code section.

## Risks

- Tools that save by replacing the file break the symlink (suspects: Claude
  Code `settings.json` via `/model` etc.). Verify Claude Code on this machine
  before relying on it; `install.sh --check` detects it. If Claude replaces
  the link, fall back to copy-on-install + a documented copy-back for that
  one file.
- Switching this machine can leave a broken shell mid-way: keep a second
  terminal open with the old shell until step 5 of "Switching this machine"
  passes; `*.bak` files allow rollback.

## Left to the builder

Exact apt package names, completion list, terminal
title mechanism, `.gitignore` pruning (note: `home/.gitignore` also acts as the repo's ignore
file for everything under `home/`), how `install.sh` handles `*.example`,
commit granularity (several small commits). lazygit/lazydocker configs are
empty and stay untracked.
