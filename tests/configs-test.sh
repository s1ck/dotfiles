#!/usr/bin/env bash
source "$(dirname "$0")/lib.sh"

test_layout() {
  local f
  for f in .vimrc .tmux.conf bootstrap.sh brew.sh cargo-setup.sh .macos .osx bin \
           .zsh_profile .fzf.zsh .config/htop .config/karabiner; do
    assert_false "$f removed" test -e "$REPO/$f"
  done
  for f in home/.config/helix/config.toml home/.ideavimrc home/.config/starship.toml \
           home/.claude/CLAUDE.md home/.claude/settings.json \
           home/.config/git/ignore home/.config/git/attributes; do
    assert_true "$f present" test -f "$REPO/$f"
  done
  assert_eq "" "$(git -C "$REPO" ls-files | grep -E '(^|/)\.DS_Store$|^\.claude/')" "no stray tracked files"
}

run_tests
