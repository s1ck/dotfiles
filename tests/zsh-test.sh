#!/usr/bin/env bash
# shellcheck source=tests/lib.sh
source "$(dirname "$0")/lib.sh"

# Start an interactive zsh in a fresh HOME with the dotfiles installed.
zi() { zsh -i -c "$1" 2>&1; }
setup_home() { mk_home; "$REPO/install.sh" >/dev/null; }

test_syntax() {
  local f
  for f in .zshenv .zshrc .zsh/aliases.zsh .zsh/functions.zsh; do
    assert_true "$f parses" zsh -n "$REPO/home/$f"
  done
}

test_starts_clean() {
  setup_home
  assert_eq "" "$(zi exit)" "no startup output"
}

test_starts_without_tools() {
  setup_home
  assert_eq "" "$(PATH=/usr/bin:/bin zi exit)" "no startup output without tools"
}

# Ubuntu's /etc/zsh/zshrc runs its own compinit unless this is set; two
# compinit runs with different fpaths rewrite the dump on every start.
# shellcheck disable=SC2016 # expands in the zsh under test
test_skips_global_compinit() {
  setup_home
  assert_eq "1" "$(zi 'print -r -- ${skip_global_compinit:-unset}')" "skip_global_compinit set"
}

test_options() {
  setup_home
  local out; out=$(zi setopt)
  assert_contains sharehistory "$out" "share_history"
  assert_contains autocd "$out" "auto_cd"
  assert_contains autopushd "$out" "auto_pushd"
  assert_not_contains correct "$out" "no correction"
}

test_keys() {
  setup_home
  assert_contains up-line-or-beginning-search "$(zi "bindkey '^[[A'")" "up arrow"
  assert_contains edit-command-line "$(zi "bindkey '^X^E'")" "edit in editor"
}

test_aliases() {
  setup_home
  local out; out=$(zi alias)
  local a
  for a in "g=git" "c=cargo" "gw=./gradlew" "lg=lazygit" "j=just"; do
    assert_contains "$a" "$out" "alias $a"
  done
  for a in catsay cataas pdf rshell htop localip ips ctrlc dt; do
    assert_false "alias $a gone" grep -q "^$a=" <<<"$out"
  done
}

test_functions() {
  setup_home
  local f
  for f in md cdgitroot targz fs jdk git-delete-merged gwt gswt fzf_log hx-update zj; do
    assert_contains "$f: function" "$(zi "whence -w $f")" "function $f"
  done
  for f in server s e catsay; do
    assert_contains "$f: none" "$(zi "whence -w $f")" "function $f gone"
  done
}

zj_in() { (cd "$1" && PATH="$HOME/stub:$PATH" zi "unset ZELLIJ; $2 zj"); grep -v list-sessions "$HOME/zellij.log"; : > "$HOME/zellij.log"; }

test_zj() {
  setup_home; stub_zellij
  git init -q "$HOME/proj" && mkdir -p "$HOME/proj/sub" "$HOME/plain"
  assert_eq "$HOME/proj|-s proj -n dev" "$(zj_in "$HOME/proj/sub")" "new session at repo root"
  assert_eq "$HOME/proj/sub|attach --force-run-commands proj" "$(STUB_SESSIONS=$'other\nproj' zj_in "$HOME/proj/sub")" "attach existing"
  assert_eq "$HOME/proj/sub|action new-tab --layout dev --cwd $HOME/proj --name proj" "$(zj_in "$HOME/proj/sub" "ZELLIJ=0;")" "new tab inside zellij"
  assert_eq "$HOME/plain|-s plain -n dev" "$(zj_in "$HOME/plain")" "outside git uses cwd"
}

test_claude_here() {
  mk_home
  local bin="$HOME/fakebin" state="$HOME/.local/state/linear-agent/state.json"
  mkdir -p "$bin" "$HOME/agent" "$HOME/closed" "$HOME/other" "$(dirname "$state")"
  printf '#!/bin/sh\necho "claude $*"\n' > "$bin/claude"; chmod +x "$bin/claude"
  here() { (cd "$1" && PATH="$bin:$PATH" "$REPO/home/bin/claude-here"); }
  rm -f "$state"
  assert_eq "claude " "$(here "$HOME/agent")" "starts claude without linear-agent state"
  printf '{"A-1": {"path": "%s", "session": "abc"}, "A-2": {"path": "%s", "session": null}}' \
    "$HOME/agent" "$HOME/closed" > "$state"
  assert_eq "claude attach abc" "$(here "$HOME/agent")" "attaches to the worktree's agent session"
  assert_eq "claude " "$(here "$HOME/closed")" "starts claude if the agent session is gone"
  assert_eq "claude " "$(here "$HOME/other")" "starts claude in other worktrees"
}

test_envrun() {
  command -v direnv >/dev/null || return 0
  setup_home
  mkdir -p "$HOME/a" "$HOME/b"
  echo 'export WT_A=a' > "$HOME/a/.envrc"; echo 'export WT_A=b' > "$HOME/b/.envrc"
  direnv allow "$HOME/a"; direnv allow "$HOME/b"
  local stale; mapfile -t stale < <(cd "$HOME/a" && direnv exec . env | grep '^DIRENV_')
  # started from b with a's direnv state inherited, as zellij does after `gwt b && zj`
  assert_eq b "$(cd "$HOME/b" && env "${stale[@]}" WT_A=a "$REPO/home/bin/envrun" printenv WT_A 2>/dev/null)" "b's envrc wins"
  assert_eq ok "$(cd "$HOME" && "$REPO/home/bin/envrun" echo ok 2>/dev/null)" "runs without an envrc"
  echo 'export WT_A=c' > "$HOME/b/.envrc"
  assert_eq ok "$(cd "$HOME/b" && "$REPO/home/bin/envrun" echo ok 2>/dev/null)" "runs with a blocked envrc"
}

cb() { env -u WAYLAND_DISPLAY "$@" "$REPO/home/bin/cb"; }

test_cb_osc52_tty_file() {
  setup_home
  printf hi | cb CB_TTY="$HOME/tty" >/dev/null
  assert_eq "$(printf '\e]52;c;aGk=\a' | od -An -c)" "$(od -An -c < "$HOME/tty" 2>/dev/null)" "OSC 52 to the tty when stdout is redirected"
}

test_cb_osc52_no_tty() {
  setup_home
  assert_eq "$(printf '\e]52;c;aGk=\a' | od -An -c)" "$(printf hi | cb CB_TTY=/nonexistent/tty | od -An -c)" "falls back to stdout without a tty"
}

# shellcheck disable=SC2016 # expanded by the stub
test_cb_wayland() {
  setup_home
  mkdir -p "$HOME/stub"
  printf '#!/bin/sh\ncat > "$HOME/clip"\n' > "$HOME/stub/wl-copy"; chmod +x "$HOME/stub/wl-copy"
  assert_eq "" "$(printf hi | PATH="$HOME/stub:$PATH" WAYLAND_DISPLAY=x "$REPO/home/bin/cb")" "nothing on stdout"
  assert_eq hi "$(cat "$HOME/clip" 2>/dev/null)" "wl-copy got the text"
}

test_cb_on_path() {
  setup_home
  assert_eq "$HOME/bin/cb" "$(zi 'whence -p cb')" "cb is the ~/bin script"
  assert_eq "cb: command" "$(zi 'whence -w cb')" "no cb function or alias"
}

test_no_omz() {
  assert_false "no oh-my-zsh references" grep -rq oh-my-zsh "$REPO/home"
}

test_terminal_title() {
  setup_home
  assert_contains "_title_precmd" "$(zi "echo \$precmd_functions")" "precmd sets the title"
  assert_contains "_title_preexec" "$(zi "echo \$preexec_functions")" "preexec sets the title"
}

# shellcheck disable=SC2016 # expands in the stub or the shell under test
test_gwt_fails_when_git_fails() {
  setup_home
  git init -q "$HOME/proj"
  assert_eq "1 $HOME/proj" "$(cd "$HOME/proj" && zi 'git() { echo partial; return 1; }; gwt x; echo "$? $PWD"')" "gwt reports the failure"
  assert_eq "1 $HOME/proj" "$(cd "$HOME/proj" && zi 'git() { echo partial; return 1; }; gswt x; echo "$? $PWD"')" "gswt reports the failure"
  assert_eq "0 $HOME" "$(cd "$HOME/proj" && zi 'git() { echo noise; echo $HOME; }; gwt x; echo "$? $PWD"')" "gwt enters the last line's path"
}

# shellcheck disable=SC2016 # expands in the zsh under test
test_terminal_title_is_literal() {
  setup_home
  assert_eq "$(printf '\e]0;printf "a\\nb\\a" x\a' | od -An -c)" "$(zi '_title_preexec '\''printf "a\nb\a"'\''$'\''\n'\''x' | od -An -c)" "backslashes kept, newline becomes a space"
}

# Type $1, press Tab in a real interactive zsh (completion needs a terminal) and
# print the terminal output, which has the resulting line as GOT[...].
# shellcheck disable=SC2016 # expands in the zsh under test
complete_line() {
  CMD=$1 timeout 20 zsh -f -c '
    zmodload zsh/zpty
    zpty z "TERM=xterm zsh -i"
    zpty -w z "PS1=READY\\>; show() { print -r -- \"GOT[\$BUFFER]\"; BUFFER=; zle accept-line }; zle -N show; bindkey ^G show"
    zpty -r z x "*READY>*"
    zpty -wn z "$CMD"$'\''\t\a'\''
    zpty -r z x "*GOT\[*\]*"
    print -r -- "$x"'
}

test_worktree_completion() {
  setup_home
  git init -q -b main "$HOME/proj"
  cd "$HOME/proj" || return
  git -c user.name=t -c user.email=t@t commit -q --allow-empty -m init
  git branch other
  git update-ref refs/remotes/origin/remote-only HEAD
  git worktree add -q -b feat/linked "$HOME/proj-feat-linked"
  local cmd
  for cmd in 'git wtrm ' 'g wtrm '; do
    assert_contains "GOT[${cmd}feat/linked ]" "$(complete_line "$cmd")" "${cmd}<Tab> completes the only linked worktree"
  done
  for cmd in 'git swt ' 'git switch-wt ' 'gswt '; do
    assert_contains "GOT[${cmd}other ]" "$(complete_line "${cmd}ot")" "${cmd}<Tab> completes a local branch"
    assert_contains "GOT[${cmd}remote-only ]" "$(complete_line "${cmd}rem")" "${cmd}<Tab> completes an origin branch"
  done
}

run_tests
