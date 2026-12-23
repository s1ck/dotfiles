# Create a new directory and enter it
md() {
  mkdir -p "$@" && cd "$_"
}

# Change to the git root directory
cdgitroot() {
  local cdup="$(git rev-parse --show-cdup)"
  [[ -n "$cdup" ]] && cd "$cdup"
}

# Create a .tar.gz archive, using `zopfli`, `pigz` or `gzip` for compression
targz() {
  local tmpFile="${@%/}.tar"
  tar -cvf "${tmpFile}" "${@}" || return 1
  local size=$(stat -c"%s" "${tmpFile}")
  local cmd=gzip
  if (( size < 52428800 )) && (( $+commands[zopfli] )); then
    cmd=zopfli
  elif (( $+commands[pigz] )); then
    cmd=pigz
  fi
  echo "Compressing .tar ($((size / 1000)) kB) using \`${cmd}\`…"
  "${cmd}" -v "${tmpFile}" || return 1
  [[ -f "${tmpFile}" ]] && rm "${tmpFile}"
  echo "${tmpFile}.gz ($(( $(stat -c"%s" "${tmpFile}.gz") / 1000 )) kB) created successfully."
}

# Size of a file or total size of a directory
fs() {
  if [[ -n "$@" ]]; then
    du -sbh -- "$@"
  else
    du -sbh .[^.]* ./*
  fi
}

# Switch the JDK of this shell
jdk() {
  eval $(jdkman "$@")
}

# Rebuild helix from master in ~/Devel/Rust/helix (runtime is linked there)
hx-update() {
  local dir=~/Devel/Rust/helix
  git -C $dir pull --ff-only &&
    cargo install --path $dir/helix-term --locked &&
    hx --grammar fetch &&
    hx --grammar build
}

# Offer merged branches for deletion (one prompt per branch)
git-delete-merged() {
  git merged ${1:-HEAD} |
    fzf --print0 --multi --preview="git log --color=always {} --" |
    xargs -0 -p -n1 git branch --delete
}

# Like git-delete-merged, but deletes all selected branches without asking
git-delete-merged-force() {
  git merged ${1:-HEAD} |
    fzf --print0 --multi --preview="git log --color=always {} --" |
    xargs -0 git branch --delete --force
}

# Local and origin branches, most recent first, without the origin/ prefix
_wt_branches() {
  git for-each-ref --sort=-committerdate --format='%(refname:short)' refs/heads refs/remotes/origin |
    sed 's#^origin/##' | grep -vx 'origin\|HEAD' | awk '!seen[$0]++'
}

# Create a new branch off the remote default branch in a sibling worktree and cd into it
gwt() {
  local out; out=$(git wt "$@") && cd "${out##*$'\n'}"
}

# Switch to an existing branch in its own worktree (reusing one if present) and cd into it.
# Without an argument, pick the branch with fzf.
gswt() {
  local b=${1:-$(_wt_branches | fzf --height 40% --reverse --prompt='branch> ' \
    --preview 'git log --oneline --color=always -20 {} 2>/dev/null || git log --oneline --color=always -20 origin/{}')}
  [[ -n $b ]] || return 1
  local out; out=$(git switch-wt "$b") && cd "${out##*$'\n'}"
}

# `gswt **<TAB>` completion
_fzf_complete_gswt() {
  _fzf_complete --prompt='branch> ' -- "$@" < <(_wt_branches)
}

# `git swt <TAB>` and `gswt <TAB>`: local and origin branches, most recent first
_git-swt() {
  local -a branches expl
  branches=(${(f)"$(_wt_branches 2>/dev/null)"})
  (( CURRENT == 2 )) && _wanted -V branches expl 'branch' compadd -a branches
}
_git-switch-wt() { _git-swt "$@" }
# git's `sl` alias sources this file in a shell without compinit
(( $+functions[compdef] )) && compdef _git-swt gswt

# `git wtrm <TAB>`: branches checked out in linked worktrees (the first entry is the main one)
_git-wtrm() {
  local -a branches expl
  branches=(${(f)"$(git worktree list --porcelain 2>/dev/null |
    awk '/^worktree /{n++} n>1 && sub("^branch refs/heads/", "")')"})
  (( CURRENT == 2 )) && _wanted worktrees expl 'worktree branch' compadd -a branches
}

# Pick a commit with fzf, copy its hash and show it
fzf_log() {
  local hash
  hash=$(git log --color=always --format="%C(auto)%h%d %s %C(black)%C(bold)%cr" "$@" | fzf --ansi | awk '{print $1}')
  [[ -n $hash ]] || return 1
  echo -n $hash | cb
  git show $hash
}

# Open the zellij session for this worktree (named after its folder) with the `dev` layout:
# attach if it exists, create it otherwise; inside zellij, open a new tab instead.
zj() {
  local root name
  root=$(git rev-parse --show-toplevel 2>/dev/null) || root=$PWD
  name=${root:t}
  if [[ -n $ZELLIJ ]]; then
    zellij action new-tab --layout dev --cwd "$root" --name "$name"
  elif zellij list-sessions -s 2>/dev/null | grep -qxF "$name"; then
    zellij attach --force-run-commands "$name"  # restored sessions start claude/lazygit right away
  else
    (cd "$root" && zellij -s "$name" -n dev)
  fi
}
