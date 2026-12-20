#!/usr/bin/env bash
# shellcheck source=tests/lib.sh
source "$(dirname "$0")/lib.sh"
export GIT_CONFIG_NOSYSTEM=1

# Fresh HOME with dotfiles + identity, and a clone of a bare origin whose
# default branch is $1. Leaves cwd in the clone.
setup_repo() {
  mk_home; "$REPO/install.sh" >/dev/null
  printf '[user]\n\tname = Test\n\temail = test@example.com\n' > "$HOME/.gitconfig.local"
  git init -q --bare -b "$1" "$HOME/origin.git"
  git clone -q "$HOME/origin.git" "$HOME/seed" 2>/dev/null
  git -C "$HOME/seed" commit -q --allow-empty -m root
  git -C "$HOME/seed" push -q origin "HEAD:$1"
  git clone -q "$HOME/origin.git" "$HOME/proj"
  cd "$HOME/proj"
}

wt_roundtrip() {
  setup_repo "$1"
  git wt feat-x >/dev/null 2>&1
  assert_true "worktree created" test -d "$HOME/proj-feat-x"
  assert_eq "$(git rev-parse "origin/$1")" "$(git -C "$HOME/proj-feat-x" rev-parse HEAD)" "based on origin/$1"
  git wtrm feat-x >/dev/null 2>&1
  assert_false "worktree removed" test -d "$HOME/proj-feat-x"
  assert_false "merged branch deleted" git rev-parse --verify -q refs/heads/feat-x
}

test_wt_main()   { wt_roundtrip main; }
test_wt_master() { wt_roundtrip master; }

test_wt_without_origin_head() {
  setup_repo main
  git symbolic-ref -d refs/remotes/origin/HEAD
  git wt feat-y >/dev/null 2>&1
  assert_true "worktree created without origin/HEAD" test -d "$HOME/proj-feat-y"
}

test_up_and_defbranch() {
  setup_repo main
  assert_eq main "$(git defbranch)" "defbranch"
}

test_identity_from_local() {
  setup_repo main
  assert_eq test@example.com "$(git config user.email)" "identity via include"
  assert_eq "" "$(git config -f "$REPO/home/.gitconfig" --get user.email)" "no identity in repo"
  # shellcheck disable=SC2088 # literal ~ is what the config holds
  assert_eq "~/.gitconfig.local" "$(git config -f "$REPO/home/.gitconfig" --get include.path)" "include path"
}

test_removed_aliases() {
  local a
  for a in dad very copr; do
    assert_eq "" "$(git config -f "$REPO/home/.gitconfig" --get alias.$a)" "alias $a gone"
  done
  assert_true "alias lb present" git config -f "$REPO/home/.gitconfig" --get alias.lb
  assert_false "no pick" grep -q 'pick |' "$REPO/home/.gitconfig"
  assert_false "no old zsh_functions path" grep -q 'zsh_functions' "$REPO/home/.gitconfig"
}

test_no_macos_or_git_protocol() {
  local k
  for k in core.trustctime core.precomposeunicode core.excludesfile core.attributesfile; do
    assert_eq "" "$(git config -f "$REPO/home/.gitconfig" --get $k)" "$k gone"
  done
  assert_false "no git:// rewrites" grep -q 'git://' "$REPO/home/.gitconfig"
}

test_claude_md_wording() {
  assert_eq 0 "$(grep -c 'origin/master' "$REPO/home/.claude/CLAUDE.md")" "CLAUDE.md wording"
}

run_tests
