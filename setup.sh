#!/usr/bin/env bash
# Install the terminal toolchain on Pop!_OS. Safe to re-run: every section
# skips what is already there.
#
#   ./setup.sh                 run all sections in order
#   ./setup.sh rust helix      run only the named sections
#   ./setup.sh update_binaries reinstall the latest GitHub release binaries
#   ./setup.sh --no-sudo       without root: skip apt and the shell change,
#                              install apt-only tools into ~ instead
#
# Installers run with their "don't touch shell profiles" options: PATH and
# shell init are owned by home/.zshenv and home/.zshrc.
set -euo pipefail

BIN="$HOME/.local/bin"
# Tools installed by earlier sections must be found by later ones and by re-runs.
export PATH="$BIN:$HOME/.cargo/bin:$PATH"

NO_SUDO=${NO_SUDO:-0}

APT_PACKAGES=(
  curl ca-certificates zip unzip zsh git jq direnv btop xclip xsel wl-clipboard alacritty fd-find
  shellcheck build-essential pkg-config libssl-dev lldb python3-pylsp bind9-dnsutils
)

# Not needed on a machine reached over ssh; left out of the --no-sudo report.
DESKTOP_PACKAGES=(alacritty wl-clipboard xclip xsel)

CARGO_TOOLS=(
  action-validator atuin bacon bat cargo-update difftastic du-dust eza
  git-delta git-interactive-rebase-tool hyperfine jdkman just mdcat ripgrep
  ripunzip rustfilt samply starship taplo-cli tokei topgrade xh zellij zoxide
)

UV_TOOLS=(snowflake-cli ty py-spy)

# GitHub release binaries: repo|asset regex (case-insensitive)
RELEASES=(
  'junegunn/fzf|linux_amd64\.tar\.gz$'
  'jesseduffield/lazygit|linux_x86_64\.tar\.gz$'
  'jesseduffield/lazydocker|linux_x86_64\.tar\.gz$'
  'direnv/direnv|linux-amd64$'
  'koalaman/shellcheck|linux\.x86_64\.tar\.gz$'
  'go-task/task|task_linux_amd64\.tar\.gz$'
)

CLAUDE_PLUGINS=(superpowers@claude-plugins-official rust-analyzer-lsp@claude-plugins-official)

HELIX_DIR="$HOME/Devel/Rust/helix"

section() { printf '\n== %s\n' "$1"; }
have() { command -v "$1" >/dev/null 2>&1; }

# Latest release asset URL of a GitHub repo whose name matches a regex.
# Authenticated when GH_TOKEN/GITHUB_TOKEN or a gh login exists: anonymous API
# calls are limited to 60 an hour per IP.
release_url() {
  local tok=${GH_TOKEN:-${GITHUB_TOKEN:-}} auth=()
  if [[ -z "$tok" ]] && have gh; then tok=$(gh auth token 2>/dev/null || true); fi
  if [[ -n "$tok" ]]; then auth=(-H "Authorization: Bearer $tok"); fi
  curl -fsSL "${auth[@]}" "https://api.github.com/repos/$1/releases/latest" |
    jq -r --arg re "$2" '.assets[] | select(.name | test($re; "i")) | .browser_download_url' | head -1
}

# Asset regex for a repo from RELEASES.
asset_re() {
  local r
  for r in "${RELEASES[@]}"; do [[ "${r%%|*}" == "$1" ]] && echo "${r#*|}"; done
}

# Download a release asset (archive or plain binary) and put the named binary into ~/.local/bin.
install_release_bin() {
  local repo=$1 bin=$2 tmp url src
  url=$(release_url "$repo" "$(asset_re "$repo")") || url=""
  if [[ -z "$url" ]]; then
    echo "no release asset for $repo matching '$(asset_re "$repo")' (API rate limit? set GH_TOKEN or log in with gh)" >&2
    return 1
  fi
  tmp=$(mktemp -d)
  if ! curl -fsSL -o "$tmp/download" "$url"; then
    rm -rf "$tmp"
    return 1
  fi
  if [[ "$url" =~ \.(tar\.gz|tgz|tar\.xz)$ ]]; then
    tar -xf "$tmp/download" -C "$tmp"
    src=$(find "$tmp" -type f -name "$bin" | head -1)
  else
    src="$tmp/download"
  fi
  mkdir -p "$BIN"
  install -m 0755 "$src" "$BIN/$bin"
  rm -rf "$tmp"
  echo "installed $bin"
}

# Non-desktop APT_PACKAGES that are neither installed nor provided by a command
# of the same name (e.g. installed into ~ by user_packages), space-separated.
missing_apt() {
  local p missing=()
  for p in "${APT_PACKAGES[@]}"; do
    [[ " ${DESKTOP_PACKAGES[*]} " == *" $p "* ]] && continue
    dpkg -s "$p" >/dev/null 2>&1 && continue
    case $p in
      fd-find) have fd || have fdfind ;;
      python3-pylsp) have pylsp ;;
      bind9-dnsutils) have dig ;;
      *) have "$p" ;;
    esac && continue
    missing+=("$p")
  done
  echo "${missing[*]}"
}

# Ubuntu's lldb ships only a versioned lldb-dap-<n>; helix looks for lldb-dap.
link_lldb_dap() {
  have lldb-dap && return
  local dap
  dap=$(find "$1" -name 'lldb-dap-*' 2>/dev/null | sort -V | tail -1) || true
  [[ -n "$dap" ]] || return 0
  mkdir -p "$BIN"
  ln -sf "$dap" "$BIN/lldb-dap"
}

apt_packages() {
  section apt
  have curl || { sudo apt-get update && sudo apt-get install -y curl ca-certificates; }
  if [[ ! -f /etc/apt/sources.list.d/github-cli.list ]]; then
    # gh from GitHub's own repo; Ubuntu's lags behind.
    sudo mkdir -p -m 755 /etc/apt/keyrings
    curl -fsSL https://cli.github.com/packages/githubcli-archive-keyring.gpg |
      sudo tee /etc/apt/keyrings/githubcli-archive-keyring.gpg >/dev/null
    sudo chmod go+r /etc/apt/keyrings/githubcli-archive-keyring.gpg
    echo "deb [arch=$(dpkg --print-architecture) signed-by=/etc/apt/keyrings/githubcli-archive-keyring.gpg] https://cli.github.com/packages stable main" |
      sudo tee /etc/apt/sources.list.d/github-cli.list >/dev/null
  fi
  local missing=()
  for p in "${APT_PACKAGES[@]}" gh; do
    dpkg -s "$p" >/dev/null 2>&1 || missing+=("$p")
  done
  if ((${#missing[@]})); then
    sudo apt-get update
    sudo apt-get install -y "${missing[@]}"
  fi
  mkdir -p "$BIN"
  [[ -e "$BIN/fd" ]] || ln -s "$(command -v fdfind)" "$BIN/fd"
  link_lldb_dap /usr/bin
}

# The font alacritty.toml names; its icons are used by the prompt and eza.
fonts() {
  section fonts
  if [[ -n "$(fc-list 'JetBrainsMono Nerd Font')" ]]; then echo "present"; return; fi
  local dir="$HOME/.local/share/fonts/JetBrainsMonoNerdFont"
  mkdir -p "$dir"
  curl -fsSL https://github.com/ryanoasis/nerd-fonts/releases/latest/download/JetBrainsMono.tar.xz |
    tar -xJ -C "$dir"
  fc-cache "$dir"
}

fzf_release() {
  section fzf
  # Pop's apt fzf (0.44) predates `fzf --zsh`.
  if [[ -x "$BIN/fzf" ]]; then echo "present"; return; fi
  install_release_bin junegunn/fzf fzf
}

rust() {
  section rust
  if ! have rustup && [[ ! -x "$HOME/.cargo/bin/rustup" ]]; then
    curl -fsSL https://sh.rustup.rs | sh -s -- -y --no-modify-path
  fi
  # shellcheck source=/dev/null
  . "$HOME/.cargo/env"
  rustup toolchain install stable nightly --no-self-update
  rustup component add clippy rust-analyzer rustfmt rust-src llvm-tools-preview
  rustup component add --toolchain nightly clippy rustfmt rust-src miri
}

cargo_tools() {
  section cargo
  # shellcheck source=/dev/null
  . "$HOME/.cargo/env"
  local installed
  installed=$(cargo install --list | awk '/^[^ ]/ {print $1}')
  for t in "${CARGO_TOOLS[@]}"; do
    grep -qx "$t" <<<"$installed" || cargo install --locked "$t"
  done
}

helix() {
  section helix
  # Tracks master in a local clone; hx-update (functions.zsh) rebuilds it.
  # shellcheck source=/dev/null
  . "$HOME/.cargo/env"
  if [[ ! -d "$HELIX_DIR" ]]; then
    git clone https://github.com/helix-editor/helix "$HELIX_DIR"
  fi
  mkdir -p "$HOME/.config/helix"
  [[ -e "$HOME/.config/helix/runtime" ]] || ln -s "$HELIX_DIR/runtime" "$HOME/.config/helix/runtime"
  if ! have hx; then
    cargo install --path "$HELIX_DIR/helix-term" --locked
    hx --grammar fetch
    hx --grammar build
  fi
}

# --no-sudo stand-in for apt_packages: apt-only tools from releases and cargo.
user_packages() {
  section "user packages"
  have direnv || install_release_bin direnv/direnv direnv
  have shellcheck || install_release_bin koalaman/shellcheck shellcheck
  have fd || have fdfind || cargo install --locked fd-find
  link_lldb_dap /usr/bin
  local m
  m=$(missing_apt)
  if [[ -n "$m" ]]; then
    echo "ask an admin for: sudo apt-get install $m"
  else
    echo "apt packages: all present"
  fi
}

uv_tools() {
  section uv
  if ! have uv; then
    curl -LsSf https://astral.sh/uv/install.sh | env UV_NO_MODIFY_PATH=1 sh
  fi
  local installed
  installed=$(uv tool list 2>/dev/null | awk '/^[^-]/ {print $1}')
  for t in "${UV_TOOLS[@]}"; do
    grep -qx "$t" <<<"$installed" || uv tool install "$t"
  done
}

sdkman() {
  section sdkman
  if [[ -d "$HOME/.sdkman" ]]; then echo "present"; return; fi
  curl -fsSL "https://get.sdkman.io?rcupdate=false" | bash
}

binaries() {
  section binaries
  have lazygit || install_release_bin jesseduffield/lazygit lazygit
  have lazydocker || install_release_bin jesseduffield/lazydocker lazydocker
  have task || install_release_bin go-task/task task
}

# Reinstall the latest release of every RELEASES binary in ~/.local/bin (each is
# named like its repo). Copies elsewhere, e.g. from apt, are left alone.
update_binaries() {
  section "update binaries"
  local r repo bin
  for r in "${RELEASES[@]}"; do
    repo=${r%%|*} bin=${r%%|*}
    bin=${bin#*/}
    if [[ -x "$BIN/$bin" ]]; then
      install_release_bin "$repo" "$bin"
    else
      echo "$bin: not in $BIN, skipped"
    fi
  done
}

claude_code() {
  section claude
  have claude || curl -fsSL https://claude.ai/install.sh | bash
  local installed
  installed=$(claude plugin list 2>/dev/null || true)
  for p in "${CLAUDE_PLUGINS[@]}"; do
    grep -qF "$p" <<<"$installed" || claude plugin install "$p"
  done
}

completions() {
  section completions
  local dir="$HOME/.zsh/completions"
  mkdir -p "$dir"
  # shellcheck source=/dev/null
  . "$HOME/.cargo/env"
  rustup completions zsh rustup >"$dir/_rustup"
  rustup completions zsh cargo >"$dir/_cargo"
  have just && just --completions zsh >"$dir/_just"
  if [[ ! -d "$HOME/.zsh/gradle-completion" ]]; then
    git clone https://github.com/gradle/gradle-completion "$HOME/.zsh/gradle-completion"
  fi
  rm -f "$HOME"/.zcompdump*  # rebuilt on the next shell start
}

gh_settings() {
  section gh
  if ! have gh; then echo "gh not installed, skipped"; return 0; fi
  gh config set git_protocol https
  grep -q '^co:' <<<"$(gh alias list 2>/dev/null)" || gh alias set co 'pr checkout'
}

login_shell() {
  section shell
  local zsh
  zsh=$(command -v zsh)
  if [[ "$(getent passwd "$USER" | cut -d: -f7)" != "$zsh" ]]; then
    chsh -s "$zsh"
  else
    echo "zsh is the login shell"
  fi
}

SECTIONS=(apt_packages fonts fzf_release rust cargo_tools helix uv_tools sdkman binaries
  claude_code completions gh_settings login_shell)

# Sections to run: all of SECTIONS, or with NO_SUDO the root-free variant.
sections() {
  local s
  for s in "${SECTIONS[@]}"; do
    if ((NO_SUDO)); then
      case $s in
        apt_packages | fonts | login_shell) continue ;;
        cargo_tools) echo "$s"; echo user_packages; continue ;;
      esac
    fi
    echo "$s"
  done
}

main() {
  if [[ "${1:-}" == --no-sudo ]]; then NO_SUDO=1; shift; fi
  local s todo
  if (($#)); then todo=("$@"); else mapfile -t todo < <(sections); fi
  for s in "${todo[@]}"; do "$s"; done
  printf '\nDone. Next: ./install.sh, then the local files in README.md.\n'
}

[[ "${1:-}" == "--source-only" ]] || main "$@"
