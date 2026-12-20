# Same setup on the remote dev box (no sudo) — design

## Status
- Done (2026-12-20): `setup.sh --no-sudo`, `cb` via OSC 52 and lazygit copy,
  reviewed; rolled out on the remote (setup, local files, install, atuin
  import, old oh-my-zsh files removed, zellij 0.46 after reboot).
- Fixed during rollout: Ubuntu's global compinit doubled startup work
  (`skip_global_compinit=1` in `.zshenv`, 1.15 s → 0.14 s); clang on the
  remote needed `libstdc++-14-dev` (installed by the admin user).
- Verified by the user: `zj` and `cb` over ssh from alacritty.
- Next: none.
- Deferred minors: non-numeric `NO_SUDO` runs nothing; fdfind-only leaves no
  `fd`; an archive without the binary leaves its temp dir;
  `./setup.sh <section> --no-sudo` treats the flag as a section.
- Open: atuin sync (hosted server) postponed by the user.

## Why
Most work happens over `ssh <remote>` from a plain alacritty window (no local
zellij around it). The remote should feel like this machine: same shell, tools,
git aliases, zellij/worktree workflow and Claude Code config. No sudo there;
another user can install packages if asked.

## Findings (remote)
- Ubuntu 24.04, zsh is already the login shell; gcc, make, libssl-dev,
  pkg-config, git, curl, jq, unzip present → every tool can be installed in
  `$HOME`. Nothing needs the sudo user.
- Old dotfiles clone on the deleted `s1ck-linux` branch, clean; oh-my-zsh and
  old `.zsh_*` files in use.
- Shadowing leftovers: `~/.local/bin/hx` (25.07.1 release) and
  `~/.local/bin/interactive-rebase-tool` sit before `~/.cargo/bin` on PATH;
  `~/.config/helix/runtime` is a real directory.
- `~/.zsh_extra` runs `git config --global` on every shell start (same bug as
  fixed locally). `~/.zshrc` has two lines worth keeping: nvm, and the
  ssh-agent socket link that keeps forwarding working in long-lived sessions.
- zellij 0.45 with running sessions; the user closes them before the upgrade.

## Goals
- `./setup.sh --no-sudo` installs the whole terminal toolchain without root.
- `cb` copies to the local clipboard from the remote too.
- Roll out on the remote: same repo, `install.sh`, machine bits in local files.

## Non-goals
- Desktop pieces on the remote: alacritty, COSMIC shortcuts, wl-clipboard.
- Atuin sync between machines (separate histories, as decided earlier).

## Approaches
1. **Same repo, `setup.sh --no-sudo`, remote-only bits in `~/.zsh_extra` (picked).**
2. Separate branch/profile per host: drifts — the problem the rework removed.
3. Configs only, tools by hand: not repeatable.

## Decisions
- `--no-sudo` (explicit flag, no auto-detection: `sudo -n` can't tell "no
  rights" from "needs a password"):
  - skips `apt_packages` (incl. the gh apt repo) and `login_shell`;
  - runs a new `user_packages` section instead: direnv (GitHub release, raw
    binary), shellcheck (GitHub release, `.tar.xz`), fd (`cargo install fd-find`);
    each only if missing;
  - reports which non-desktop `APT_PACKAGES` are missing, as one line to hand
    to the sudo user; exits 0 (report only).
- `cb`: `wl-copy` when `$WAYLAND_DISPLAY` is set, else OSC 52
  (`printf '\e]52;c;%s\a' "$(base64 -w0)"`); alacritty's default
  `osc52 = "OnlyCopy"` puts it on the local clipboard. `fzf_log` uses `cb`.
- zellij: after the user closes the sessions, `zellij delete-all-sessions`
  and `cargo install --locked --force zellij` (setup.sh only installs missing
  tools; it doesn't upgrade).
- Helix on the remote: built from master like here (remove the old release
  binary and the runtime directory first).
- Remote local files: `~/.gitconfig.local` (identity from the current
  `.zsh_extra`), `~/.zsh_extra` (agent socket link, nvm).
- Rollout runs over ssh from this machine, step by step with confirmation,
  same as the local switch: switch the clone to `main`, `setup.sh --no-sudo`,
  local files, `install.sh` (backs up to `*.bak`), `atuin import zsh`, verify,
  then remove oh-my-zsh, old `.zsh_*` files and the shadowing binaries.
- Claude Code: `~/.claude/settings.json` gets linked like here; diff the
  remote one first and carry over anything that matters.

## Left to the builder
- Asset regexes for direnv/shellcheck; test structure (no network in tests:
  test flag parsing, section list and the missing-package report via stubs).
