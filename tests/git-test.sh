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
  cd "$HOME/proj" || exit 1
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

# Local files listed in wt.link, created in the main checkout of $HOME/proj
setup_links() {
  setup_repo main
  echo local > devenv.local
  echo 'export WT_A=1' > .envrc
  mkdir -p sub && echo x > sub/x.local
  local f
  for f in devenv.local .envrc sub/x.local missing.local; do git config --add wt.link "$f"; done
}

test_wt_links_local_files() {
  setup_links
  local out; out=$(git wt feat-l 2>&1)
  local f
  for f in devenv.local .envrc sub/x.local; do
    assert_eq "$HOME/proj/$f" "$(readlink "$HOME/proj-feat-l/$f")" "$f linked"
  done
  assert_false "missing not created" test -e "$HOME/proj-feat-l/missing.local"
  assert_contains "skip missing.local" "$out" "missing reported"
  assert_eq "$HOME/proj-feat-l2" "$(git wt feat-l2 2>/dev/null | tail -1)" "path is last stdout line"
}

test_wt_link_keeps_existing() {
  setup_repo main
  echo tracked > devenv.local && git add devenv.local && git commit -qm t && git push -q origin HEAD:main
  echo local > devenv.local
  git config --add wt.link devenv.local
  git wt feat-k >/dev/null 2>&1
  assert_false "not a symlink" test -L "$HOME/proj-feat-k/devenv.local"
  assert_eq tracked "$(cat "$HOME/proj-feat-k/devenv.local")" "tracked content kept"
}

test_swt_links_local_files() {
  setup_links
  git branch other
  git swt other >/dev/null 2>&1
  assert_eq "$HOME/proj/devenv.local" "$(readlink "$HOME/proj-other/devenv.local")" "swt links"
}

test_wt_direnv_allow() {
  command -v direnv >/dev/null || return 0
  setup_links
  git wt feat-d >/dev/null 2>&1
  assert_eq 1 "$(direnv exec "$HOME/proj-feat-d" printenv WT_A 2>/dev/null)" "envrc allowed"
}


test_wtrm_deletes_session() {
  setup_repo main; stub_zellij; export PATH="$HOME/stub:$PATH"
  git wt feat-z >/dev/null 2>&1
  git wtrm feat-z >/dev/null 2>&1
  assert_contains "delete-session --force proj-feat-z" "$(cat "$HOME/zellij.log")" "session deleted"
}

test_wtrm_dirty_keeps_session() {
  setup_repo main; stub_zellij; export PATH="$HOME/stub:$PATH"
  git wt feat-q >/dev/null 2>&1
  echo dirty > "$HOME/proj-feat-q/new.txt"
  assert_false "wtrm refuses dirty worktree" git wtrm feat-q
  assert_true "worktree kept" test -d "$HOME/proj-feat-q"
  assert_not_contains delete-session "$(cat "$HOME/zellij.log")" "session kept"
}

test_wtrm_with_links() {
  setup_links; stub_zellij; export PATH="$HOME/stub:$PATH"
  git wt feat-r >/dev/null 2>&1
  git wt feat-r2 >/dev/null 2>&1
  git wtrm feat-r >/dev/null 2>&1
  assert_false "linked worktree removed" test -d "$HOME/proj-feat-r"
  assert_eq 1 "$(grep -cx /devenv.local .git/info/exclude)" "excluded once"
}

test_wtrm_inside_own_session() {
  setup_repo main; stub_zellij; export PATH="$HOME/stub:$PATH"
  git wt feat-s >/dev/null 2>&1
  local out; out=$(ZELLIJ_SESSION_NAME=proj-feat-s git wtrm feat-s 2>&1)
  assert_not_contains delete-session "$(cat "$HOME/zellij.log")" "own session not killed"
  assert_false "branch deleted" git rev-parse --verify -q refs/heads/feat-s
  assert_contains "zellij delete-session --force proj-feat-s" "$out" "tells how to remove it"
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

# Branches: merged (deletable), unmerged, wt (merged, in a worktree); on feat.
setup_merged() {
  setup_repo main
  git branch merged
  git switch -q -c unmerged && git commit -q --allow-empty -m u
  git switch -q -c feat main
  git worktree add -q -b wt "$HOME/proj-wt" 2>/dev/null
}

test_dm_keeps_default_and_worktree_branches() {
  setup_merged
  local out; out=$(git dm 2>&1)
  assert_eq "feat main unmerged wt" "$(git for-each-ref --format='%(refname:short)' refs/heads | xargs)" "only the merged branch deleted"
  assert_not_contains error "$out" "no errors"
  assert_true "nothing left to delete is fine" git dm
}

# shellcheck disable=SC2016 # expands in the stub or the shell under test
test_delete_merged_offers_only_deletable() {
  setup_merged
  mkdir "$HOME/stub"; printf '#!/bin/sh\ncat > "$HOME/offered"\n' > "$HOME/stub/fzf"; chmod +x "$HOME/stub/fzf"
  local f
  for f in git-delete-merged git-delete-merged-force; do
    PATH="$HOME/stub:$PATH" zsh -fc "source ~/.zsh/functions.zsh; $f" >/dev/null 2>&1 </dev/null
    assert_eq merged "$(cat "$HOME/offered")" "$f offers only merged"
  done
}

# origin/main moves one commit ahead of the clone.
advance_origin() {
  git -C "$HOME/seed" commit -q --allow-empty -m next
  git -C "$HOME/seed" push -q origin HEAD:main
}

test_up_default_checked_out_in_worktree() {
  setup_repo main
  git worktree add -q -b feat "$HOME/proj-feat" 2>/dev/null
  advance_origin
  cd "$HOME/proj-feat" || exit 1
  assert_true "up succeeds" git up
  assert_eq next "$(git -C "$HOME/proj" log -1 --format=%s main)" "main updated"
  assert_eq "" "$(git -C "$HOME/proj" status --porcelain)" "main worktree clean"
  assert_eq root "$(git log -1 --format=%s)" "feature branch untouched"
}

test_up_default_not_checked_out() {
  setup_repo main
  git switch -q -c feat
  advance_origin
  assert_true "up succeeds" git up
  assert_eq next "$(git log -1 --format=%s main)" "main updated"
}

test_remaster_default_checked_out_in_worktree() {
  setup_repo main
  git worktree add -q -b feat "$HOME/proj-feat" 2>/dev/null
  advance_origin
  cd "$HOME/proj-feat" || exit 1
  echo f > f && git add f && git commit -q -m mine
  assert_true "remaster succeeds" env GIT_SEQUENCE_EDITOR=true git remaster
  assert_eq "mine next root" "$(git log --format=%s | xargs)" "rebased onto origin/main"
}

# shellcheck disable=SC2016 # expands in the stub or the shell under test
test_pair_credits_picked_authors() {
  setup_repo main
  git commit -q --allow-empty --author 'Ann B <ann@example.com>' -m a
  git commit -q --allow-empty --author 'Cy D <cy@example.com>' -m c
  git commit -q --allow-empty -m mine
  echo s > staged && git add staged
  mkdir "$HOME/stub"; printf '#!/bin/sh\ntee "$HOME/offered"\n' > "$HOME/stub/fzf"; chmod +x "$HOME/stub/fzf"
  export PATH="$HOME/stub:$PATH"
  git pair >/dev/null 2>&1; git pair >/dev/null 2>&1
  assert_eq $'Ann B <ann@example.com>\nCy D <cy@example.com>' "$(cat "$HOME/offered")" "offers everyone but me"
  assert_eq $'mine\n\nCo-authored-by: Ann B <ann@example.com>\nCo-authored-by: Cy D <cy@example.com>' "$(git log -1 --format=%B | sed -e :a -e '/^\n*$/{$d;N;ba' -e '}')" "one trailer each"
  assert_eq staged "$(git diff --cached --name-only)" "staged changes stay out"
  printf '#!/bin/sh\nexit 130\n' > "$HOME/stub/fzf"
  local before; before=$(git rev-parse HEAD)
  assert_false "cancel fails" git pair
  assert_eq "$before" "$(git rev-parse HEAD)" "cancel changes nothing"
}

test_diff_output_applies() {
  setup_repo main
  mkdir d && echo x > d/f && git add d && git commit -qm d
  echo y > d/f; git diff > "$HOME/p"; git checkout -q d/f
  assert_true "git apply takes git diff output" git apply "$HOME/p"
}

test_autocorrect_asks() {
  assert_eq prompt "$(git config -f "$REPO/home/.gitconfig" --get help.autocorrect)" "mistyped commands ask first"
}

run_tests
