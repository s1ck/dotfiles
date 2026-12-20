#!/usr/bin/env bash
# shellcheck source=tests/lib.sh
source "$(dirname "$0")/lib.sh"

install() { "$REPO/install.sh" "$@"; }
COSMIC_DIR=.config/cosmic/com.system76.CosmicSettings.Shortcuts/v1

test_links_every_file() {
  mk_home; install >/dev/null
  assert_eq "$REPO/home/.gitconfig" "$(readlink "$HOME/.gitconfig")" ".gitconfig linked"
  assert_true "helix dir is a real dir" test -d "$HOME/.config/helix" -a ! -L "$HOME/.config/helix"
  local want got
  want=$(cd "$REPO/home" && find . -type f ! -name '*.example' | wc -l)
  got=$(find "$HOME" -type l | wc -l)
  assert_eq "$want" "$got" "one link per file"
}

test_idempotent() {
  mk_home; install >/dev/null
  assert_eq "" "$(install)" "second run prints nothing"
  assert_eq "" "$(find "$HOME" -name '*.bak*')" "no backups"
}

test_backs_up_real_file() {
  mk_home; echo old > "$HOME/.gitconfig"
  install >/dev/null
  assert_eq "old" "$(cat "$HOME/.gitconfig.bak")" "old content kept"
  assert_true "now a link" test -L "$HOME/.gitconfig"
}

test_backs_up_existing_backup() {
  mk_home; echo old > "$HOME/.gitconfig"; echo older > "$HOME/.gitconfig.bak"
  install >/dev/null
  assert_eq "older" "$(cat "$HOME/.gitconfig.bak")" "existing .bak untouched"
  assert_eq "old" "$(cat "$HOME"/.gitconfig.bak.*)" "second backup made"
}

test_example_copied_once() {
  [[ -f "$REPO/home/.zsh_extra.example" ]] || { echo "  skip (no example yet)"; return; }
  mk_home; install >/dev/null
  assert_true "copied, not linked" test -f "$HOME/.zsh_extra" -a ! -L "$HOME/.zsh_extra"
  echo "# mine" >> "$HOME/.zsh_extra"; install >/dev/null
  assert_contains "# mine" "$(cat "$HOME/.zsh_extra")" "local edit survives"
}

test_cosmic_copied() {
  [[ -f "$REPO/cosmic/custom" ]] || { echo "  skip (no cosmic files yet)"; return; }
  mk_home; install >/dev/null
  assert_true "regular file" test -f "$HOME/$COSMIC_DIR/custom" -a ! -L "$HOME/$COSMIC_DIR/custom"
  assert_true "same content" cmp "$REPO/cosmic/custom" "$HOME/$COSMIC_DIR/custom"
  assert_eq "" "$(install)" "cosmic idempotent"
}

test_ssh_config_mode() {
  [[ -f "$REPO/home/.ssh/config" ]] || { echo "  skip (no ssh config yet)"; return; }
  mk_home; install >/dev/null
  assert_eq "644" "$(stat -c %a "$REPO/home/.ssh/config")" "repo ssh config 0644"
  assert_eq "700" "$(stat -c %a "$HOME/.ssh")" "ssh dir 0700"
}

test_check() {
  mk_home; install >/dev/null
  assert_true "clean check" install --check
  cp --remove-destination "$REPO/home/.gitconfig" "$HOME/.gitconfig"
  local out; out=$(install --check); local rc=$?
  assert_eq 1 "$rc" "check fails"
  assert_contains "real file .gitconfig" "$out" "check names the file"
  assert_true "check changes nothing" test ! -L "$HOME/.gitconfig"
}

test_examples_not_group_writable() {
  mk_home; (umask 002; "$REPO/install.sh" >/dev/null)
  assert_eq "600" "$(stat -c %a "$HOME/.ssh/config.local")" "ssh config.local 0600 (ssh rejects group-writable)"
  assert_eq "600" "$(stat -c %a "$HOME/.zsh_extra")" "zsh_extra 0600"
}

run_tests
