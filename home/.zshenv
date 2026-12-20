# Read by every zsh (login, interactive, scripts): PATH and global compinit opt-out.
[[ -s "$HOME/.cargo/env" ]] && . "$HOME/.cargo/env"

# Ubuntu's /etc/zsh/zshrc runs compinit unless told not to; .zshrc runs its own.
skip_global_compinit=1

typeset -U path
path=("$HOME/bin" "$HOME/.local/bin" $path)
export PATH
