# Interactive zsh. Plain zsh, no framework.

## Options
setopt auto_cd auto_pushd pushd_ignore_dups pushd_minus
setopt interactive_comments no_flow_control long_list_jobs
setopt complete_in_word always_to_end
cdpath=($HOME $HOME/Devel $HOME/Devel/Java $HOME/Devel/Rust)

## History (atuin handles Ctrl+R; this is the fallback and Up-arrow source)
HISTFILE=~/.zsh_history
HISTSIZE=50000
SAVEHIST=50000
setopt share_history extended_history hist_ignore_dups hist_ignore_space
setopt hist_expire_dups_first hist_verify

## Completion
fpath=(~/.zsh/completions ~/.zsh/gradle-completion $fpath)
autoload -Uz compinit && compinit
zmodload zsh/complist
zstyle ':completion:*' menu select
zstyle ':completion:*' matcher-list 'm:{a-zA-Z}={A-Za-z}' 'r:|=*' 'l:|=* r:|=*'
zstyle ':completion:*' list-colors "${(s.:.)LS_COLORS}"
zstyle ':completion:*' use-cache on
zstyle ':completion:*' cache-path ~/.cache/zsh

## Keys (emacs mode; Up/Down search history by the typed prefix)
bindkey -e
autoload -Uz up-line-or-beginning-search down-line-or-beginning-search edit-command-line
zle -N up-line-or-beginning-search
zle -N down-line-or-beginning-search
zle -N edit-command-line
bindkey '^[[A' up-line-or-beginning-search
bindkey '^[OA' up-line-or-beginning-search
bindkey '^[[B' down-line-or-beginning-search
bindkey '^[OB' down-line-or-beginning-search
bindkey '^X^E' edit-command-line
bindkey '^[[H' beginning-of-line
bindkey '^[[F' end-of-line
bindkey '^[[3~' delete-char
bindkey '^[[1;5C' forward-word
bindkey '^[[1;5D' backward-word

## Exports
export EDITOR=hx
export GIT_EDITOR=hx
export MANPAGER='less -X'
export PYTHONIOENCODING=UTF-8
export FZF_DEFAULT_COMMAND='rg --files --hidden --follow 2> /dev/null'
export FZF_CTRL_T_COMMAND="$FZF_DEFAULT_COMMAND"
export SDKMAN_DIR="$HOME/.sdkman"
export VIRTUAL_ENV_DISABLE_PROMPT=1  # venv must not export PS1 (breaks direnv)
export FIGNORE=argo.lock

## Terminal title: directory at the prompt, command while it runs
_title_precmd()  { print -Pn '\e]0;%~\a' }
_title_preexec() { print -rn -- $'\e]0;'"${${1[1,80]}//[[:cntrl:]]/ }"$'\a' }
autoload -Uz add-zsh-hook
add-zsh-hook precmd _title_precmd
add-zsh-hook preexec _title_preexec

## Integrations (each only if installed)
(( $+commands[starship] )) && eval "$(starship init zsh)"
# fzf's script re-sets the zle option on exit, which fails without a terminal
[[ -t 0 ]] && (( $+commands[fzf] )) && source <(fzf --zsh 2>/dev/null)
(( $+commands[atuin] )) && eval "$(atuin init zsh --disable-up-arrow)"
(( $+commands[zoxide] )) && eval "$(zoxide init zsh)"
(( $+commands[direnv] )) && eval "$(direnv hook zsh)"
[[ -s "$SDKMAN_DIR/bin/sdkman-init.sh" ]] && source "$SDKMAN_DIR/bin/sdkman-init.sh"

## Aliases, functions, machine-local settings
for f in ~/.zsh/*.zsh(N); do source "$f"; done
[[ -r ~/.zsh_extra ]] && source ~/.zsh_extra
unset f
