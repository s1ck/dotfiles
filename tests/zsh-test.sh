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
  for a in "g=git" "c=cargo" "gw=./gradlew" "cb=wl-copy" "lg=lazygit" "j=just"; do
    assert_contains "$a" "$out" "alias $a"
  done
  for a in catsay cataas pdf rshell htop localip ips ctrlc dt; do
    assert_false "alias $a gone" grep -q "^$a=" <<<"$out"
  done
}

test_functions() {
  setup_home
  local f
  for f in md cdgitroot targz fs jdk git-delete-merged gwt gswt fzf_log hx-update; do
    assert_contains "$f: function" "$(zi "whence -w $f")" "function $f"
  done
  for f in server s e catsay; do
    assert_contains "$f: none" "$(zi "whence -w $f")" "function $f gone"
  done
}

test_no_omz() {
  assert_false "no oh-my-zsh references" grep -rq oh-my-zsh "$REPO/home"
}

test_terminal_title() {
  setup_home
  assert_contains "_title_precmd" "$(zi "echo \$precmd_functions")" "precmd sets the title"
  assert_contains "_title_preexec" "$(zi "echo \$preexec_functions")" "preexec sets the title"
}

run_tests
