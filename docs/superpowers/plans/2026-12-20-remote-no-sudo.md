# Remote no-sudo setup Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** `setup.sh --no-sudo` installs the toolchain without root, `cb` works over ssh, and the remote runs the same dotfiles.

**Architecture:** `setup.sh` gets a `NO_SUDO` switch that changes the section list; a `user_packages` section installs the apt-only tools from releases/cargo and reports missing apt packages. `install_release_bin` learns raw binaries and `.tar.xz`. `cb` becomes a zsh function choosing wl-copy or OSC 52.

**Tech Stack:** bash (setup.sh), zsh, bash test harness in `tests/`.

**Spec:** `docs/superpowers/specs/2026-12-20-remote-no-sudo-design.md`

## Global Constraints
- No private names in tracked files: the remote is "the remote" in docs (`.private-patterns` check).
- Default `./setup.sh` (no flag) behaves exactly as before.
- Tests make no network calls except the existing `test_release_assets` (skips offline).
- `tests/run.sh` green, shellcheck clean.

## Review Focus
- `--no-sudo` combined with named sections (`./setup.sh --no-sudo cargo_tools`).
- `--source-only` still works with and without `NO_SUDO` in the environment.
- Raw-binary download must land executable and atomic enough that a failed curl leaves no 0-byte binary on PATH.
- `cb` over ssh inside zellij (OSC 52 passthrough) — only checkable in the rollout.
- Missing-package report must not count desktop packages.

---

### Task 1: `setup.sh --no-sudo`

**Files:** Modify `setup.sh`; Create `tests/setup-test.sh`; Modify `tests/configs-test.sh` (`test_setup_sections` adds `user_packages`); Modify `README.md` (Fresh machine: no-sudo line).

**Interfaces:** Produces `NO_SUDO` (0/1, env default 0, `--no-sudo` as first arg sets 1), `sections` (prints section names, one per line), `user_packages`, `missing_apt` (prints missing non-desktop apt packages, space-separated), `DESKTOP_PACKAGES=(alacritty wl-clipboard xclip xsel)`, RELEASES entries `direnv/direnv|linux-amd64$` and `koalaman/shellcheck|linux\.x86_64\.tar\.gz$`.

- [ ] Step 1: tests in `tests/setup-test.sh` (source with `--source-only`, override functions in the same bash process):
  - `test_sections_default`: `sections` contains `apt_packages` and `login_shell`, not `user_packages`.
  - `test_sections_no_sudo`: with `NO_SUDO=1`: contains `user_packages`, not `apt_packages`/`login_shell`; order otherwise unchanged (first is `user_packages`).
  - `test_no_sudo_flag`: `main` with `--no-sudo rust` (sections stubbed to echo their name) runs only `rust`; `--no-sudo` with no sections runs `sections` under `NO_SUDO=1`.
  - `test_missing_apt`: `dpkg` stubbed to fail for `jq` and `alacritty` → `missing_apt` prints `jq` only.
  - `test_user_packages`: `have` fails for direnv/shellcheck/fd/fdfind, `install_release_bin` and `cargo` stubbed to log → log has `direnv/direnv direnv`, `koalaman/shellcheck shellcheck`, `install --locked fd-find`; with `have` succeeding → no installs.
  - `test_release_raw_binary`: `release_url` stubbed to `file://<tmp>/direnv.linux-amd64` (a small script) and `BIN=<tmp>/bin` → `install_release_bin direnv/direnv direnv` leaves an executable `<tmp>/bin/direnv`.
  - `test_release_failed_download`: `release_url` → `file:///nonexistent` → returns non-zero, no file in `BIN`.
- [ ] Step 2: `bash tests/setup-test.sh` → FAIL (functions missing).
- [ ] Step 3: implement. `install_release_bin`: archive (`.tar.gz`/`.tgz`/`.tar.xz`) → `tar -xf` into tmp; else `curl -o tmp/file`; then `install -m 0755` into `$BIN`. `user_packages` ends with `missing_apt` → `ask an admin for: …` or `apt packages: all present`. `main` strips `--no-sudo` before handling sections.
- [ ] Step 4: `tests/run.sh` → PASS; shellcheck clean. README: `./setup.sh --no-sudo` (no root: skips apt and the shell change, installs direnv/shellcheck/fd in `~`).

### Task 2: `cb` everywhere

**Files:** Modify `home/.zsh/aliases.zsh` (drop `cb` alias), `home/.zsh/functions.zsh` (`cb()`, `fzf_log` uses `cb`); Test `tests/zsh-test.sh` (`test_aliases` drops `cb=wl-copy`; `test_functions` adds `cb`).

- [ ] Step 1: tests:
  - `test_cb_osc52`: `WAYLAND_DISPLAY` unset: `printf hi | cb` outputs exactly `$'\e]52;c;aGk=\a'`.
  - `test_cb_wayland`: `WAYLAND_DISPLAY=x`, stub `wl-copy` writing stdin to a file → file contains `hi`, nothing on stdout.
- [ ] Step 2: run → FAIL.
- [ ] Step 3: implement `cb()`; OSC 52 goes to stdout (inside the terminal stdout is the tty).
- [ ] Step 4: suite green.

### Task 3: Rollout on the remote (with the user; every step confirmed first)

- [ ] Read-only check: remote clone clean; `git fetch && git switch main`; delete local `s1ck-linux`.
- [ ] Remove shadowing leftovers: `~/.local/bin/hx`, `~/.local/bin/interactive-rebase-tool`, `~/.config/helix/runtime` (directory).
- [ ] `./setup.sh --no-sudo` (long: cargo builds; run in background).
- [ ] Local files: `~/.gitconfig.local` (identity from old `.zsh_extra`), `~/.zsh_extra` (agent socket link, nvm), mode 0600.
- [ ] Diff remote `~/.claude/settings.json` against the repo's; carry over what matters (ask).
- [ ] `./install.sh`; `install.sh --check`; `atuin import zsh`.
- [ ] Verify: startup clean, keys, completions, `git defbranch`, `cb` over ssh (user pastes locally), `zj` after zellij upgrade.
- [ ] zellij: user closes sessions → `zellij delete-all-sessions -y` → `cargo install --locked --force zellij`.
- [ ] Cleanup (confirm list first): oh-my-zsh, old `.zsh_*`, `.fzf.zsh`, `.zshrc.pre-oh-my-zsh`, apt-less leftovers.
- [ ] Update `## Status` in the spec; commit + push only on the user's go.
