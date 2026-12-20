## Shortcuts
alias h="history"
alias vi="hx"
alias j="just"
alias jd="j --dry-run"
alias lg="lazygit"
alias ld="lazydocker"
alias cb="wl-copy"
alias dl="cd ~/Downloads"

## Cargo / Rust
alias c="cargo"
alias cn="cargo +nightly"

## Gradle
alias gradlew="./gradlew"
alias gw="./gradlew"
alias gr="gradle"

## Git
alias g="git"
alias gg="git status -sb"
alias gs="git status -s"
alias ga='git ap'
alias gc="git commit --verbose"
alias gac='git ap && gc'
alias gca='git ap && gc'
alias asd='git hunks && gc'

## Typos
alias whoch='which'
alias gut="git"
alias got="git"
alias gir="git"

## ls -> eza
alias ls='eza --classify --icons --group-directories-first --time-style=long-iso'
alias l1="eza --group-directories-first --oneline"   # one per line
alias l0="ls --long --git-ignore"                     # long, without .gitignored
alias l="ls --long"
alias ll="ls --long --git"                            # long, with git status
alias la="ls --long --all"

## cat -> bat
alias cat='bat --plain --theme=TwoDark'

alias grep='grep --color=auto'
alias fgrep='fgrep --color=auto'
alias egrep='egrep --color=auto'

alias week='date +%V'
alias myip="dig @resolver4.opendns.com myip.opendns.com +short"
command -v hd > /dev/null || alias hd="hexdump -C"

# Recursively delete target and build dirs
alias cleanup="find . \( -type d -name target -o -type d -name build \) -prune -exec rm -r {} +"

alias reload="exec ${SHELL} -l"
alias path='echo -e ${PATH//:/\\n}'
