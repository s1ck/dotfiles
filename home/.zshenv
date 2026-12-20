# Read by every zsh (login, interactive, scripts): PATH only.
[[ -s "$HOME/.cargo/env" ]] && . "$HOME/.cargo/env"

typeset -U path
path=("$HOME/bin" "$HOME/.local/bin" $path)
export PATH
