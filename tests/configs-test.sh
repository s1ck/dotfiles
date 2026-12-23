#!/usr/bin/env bash
# shellcheck source=tests/lib.sh
source "$(dirname "$0")/lib.sh"

test_layout() {
  local f
  for f in .vimrc .tmux.conf bootstrap.sh brew.sh cargo-setup.sh .macos .osx bin \
           .zsh_profile .fzf.zsh .config/htop .config/karabiner; do
    assert_false "$f removed" test -e "$REPO/$f"
  done
  for f in home/.config/helix/config.toml home/.ideavimrc home/.config/starship.toml \
           home/.claude/CLAUDE.md home/.claude/settings.json \
           home/.config/git/ignore; do
    assert_true "$f present" test -f "$REPO/$f"
  done
  assert_eq "" "$(git -C "$REPO" ls-files | grep -E '(^|/)\.DS_Store$|^\.claude/')" "no stray tracked files"
}

toml_get() { python3 -c 'import tomllib,sys; d=tomllib.load(open(sys.argv[1],"rb"))
for k in filter(None, sys.argv[2].split(".")): d=d[k]
print(d)' "$@"; }

test_toml_parses() {
  local f
  while IFS= read -r f; do
    assert_true "$f parses" toml_get "$f" ""
  done < <(find "$REPO/home" -name '*.toml')
}

test_settings_json() {
  assert_true "settings.json parses" python3 -m json.tool "$REPO/home/.claude/settings.json"
  assert_eq "False" "$(python3 -c 'import json,sys; print("hooks" in json.load(open(sys.argv[1])))' "$REPO/home/.claude/settings.json")" "no hooks"
}

test_alacritty_clipboard() {
  assert_eq "True" "$(toml_get "$REPO/home/.config/alacritty/alacritty.toml" selection.save_to_clipboard)" "select copies to clipboard"
}

test_topgrade_minimal() {
  assert_eq "['containers', 'gcloud']" "$(toml_get "$REPO/home/.config/topgrade.toml" misc.disable)" "topgrade disable list"
}

test_ssh_config() {
  local out; out=$(HOME=/nonexistent ssh -G -F "$REPO/copy/.ssh/config" github.com 2>&1)
  assert_contains "serveraliveinterval 30" "$out" "ssh config parses"
}

test_live_configs_present() {
  local f
  for f in home/.config/zellij/config.kdl home/.config/alacritty/alacritty.toml \
           home/.config/atuin/config.toml copy/.ssh/config home/.ssh/config.local.example \
           copy/.config/cosmic/com.system76.CosmicSettings.Shortcuts/v1/custom; do
    assert_true "$f present" test -f "$REPO/$f"
  done
  assert_eq "" "$(find "$REPO/home" -name '*.tmp' -o -name '*.bak' -o -name runtime)" "no tmp/bak/runtime"
}

test_no_private_data() {
  # Private names live in an untracked file (one ERE per line), so the
  # check itself publishes nothing. Without it, only generic names are checked.
  assert_eq "" "$(git -C "$REPO" grep -nI herdr -- home copy install.sh setup.sh)" "no herdr leftovers"
  if [[ -f "$REPO/.private-patterns" ]]; then
    assert_eq "" "$(git -C "$REPO" grep -nIE "$(paste -sd'|' "$REPO/.private-patterns")")" "no private names in tracked files"
  else
    echo "  skip private names (no .private-patterns)"
  fi
}

test_global_ignore() {
  assert_false "global ignore does not hide all dotfiles" grep -qx '\.\*' "$REPO/home/.config/git/ignore"
  assert_true "keeps claude local settings" grep -qF '**/.claude/settings.local.json' "$REPO/home/.config/git/ignore"
}

test_setup_lint() {
  assert_true "setup.sh parses" bash -n "$REPO/setup.sh"
  assert_true "install.sh parses" bash -n "$REPO/install.sh"
  if command -v shellcheck >/dev/null; then
    assert_true "shellcheck clean" shellcheck "$REPO/setup.sh" "$REPO/install.sh"
  else
    echo "  skip shellcheck (not installed)"
  fi
}

test_setup_sections() {
  local out f
  out=$(bash -c "source '$REPO/setup.sh' --source-only && declare -F" 2>&1)
  for f in apt_packages fzf_release rust cargo_tools helix uv_tools sdkman binaries \
           claude_code completions gh_settings login_shell user_packages missing_apt sections; do
    assert_contains "declare -f $f" "$out" "section $f"
  done
}

test_ssh_example_inactive() {
  assert_eq "" "$(grep -E '^[[:space:]]*(Host|IdentityFile|IdentitiesOnly)' "$REPO/home/.ssh/config.local.example")" "example has no active ssh settings"
}

test_setup_bootstrap_packages() {
  local out; out=$(bash -c "source '$REPO/setup.sh' --source-only && echo \"\${APT_PACKAGES[*]}\"")
  local p
  for p in zip unzip curl ca-certificates; do
    assert_contains " $p " " $out " "apt has $p"
  done
  assert_contains "$HOME/.local/bin:" "$(PATH=/usr/bin:/bin bash -c "source '$REPO/setup.sh' --source-only && echo \$PATH")" "setup puts ~/.local/bin on PATH"
}

test_release_assets() {
  curl -fsS -o /dev/null https://api.github.com 2>/dev/null || { echo "  skip (offline)"; return; }
  local repo re
  while IFS='|' read -r repo re; do
    assert_contains "https://" "$(bash -c "source '$REPO/setup.sh' --source-only && release_url '$repo' '$re'")" "release asset for $repo"
  done < <(bash -c "source '$REPO/setup.sh' --source-only && printf '%s\n' \"\${RELEASES[@]}\"")
}

test_zellij_dev_layout() {
  local f="$REPO/home/.config/zellij/layouts/dev.kdl"
  assert_true "dev layout exists" test -f "$f"
  local l; l=$(cat "$f" 2>/dev/null)
  assert_true "claude pane focused, 50%" grep -qE 'size="50%" command="envrun" focus=true \{ *args "claude-here"' <<<"$(tr '\n' ' ' <<<"$l")"
  assert_true "lazygit pane" grep -q 'args "lazygit"' "$f"
  assert_eq 2 "$(grep -c 'command="envrun"' <<<"$l")" "commands get the pane's direnv env"
  assert_eq 2 "$(grep -c 'size="25%"' <<<"$l")" "two 25% panes"
}

# Over ssh the prompt names the host, so the remote can't be mistaken for here.
test_starship_shows_host_over_ssh() {
  local t; t=$(mktemp -d)
  mkdir -p "$t/d"
  local out
  out=$(cd "$t/d" && SSH_CONNECTION="1.2.3.4 1 5.6.7.8 22" STARSHIP_CONFIG="$REPO/home/.config/starship.toml" starship prompt 2>/dev/null)
  assert_contains "$(hostname -s)" "$out" "host in prompt over ssh"
  out=$(cd "$t/d" && env -u SSH_CONNECTION -u SSH_CLIENT -u SSH_TTY STARSHIP_CONFIG="$REPO/home/.config/starship.toml" starship prompt 2>/dev/null)
  assert_not_contains "$(hostname -s)" "$out" "no host in prompt locally"
}

test_lazygit_copies_via_cb() {
  assert_true "lazygit copies through cb" grep -qE '^ *copyToClipboardCmd: .*\| *cb' "$REPO/home/.config/lazygit/config.yml"
}

test_ssh_local_overrides_default() {
  local t; t=$(mktemp -d); _cleanup+=("$t")
  printf 'Host foo\n\tServerAliveInterval 5\n' > "$t/config.local"
  sed "s#~/.ssh/config.local#$t/config.local#" "$REPO/copy/.ssh/config" > "$t/config"
  assert_contains "serveraliveinterval 5" "$(ssh -G -F "$t/config" foo 2>&1)" "local host overrides the default"
  assert_contains "serveraliveinterval 30" "$(ssh -G -F "$t/config" bar 2>&1)" "other hosts keep the default"
}

test_no_hardcoded_home() {
  assert_eq "" "$(grep -rnE '^[^/#]*/home/[a-z0-9]+/' "$REPO/home" "$REPO/copy")" "no absolute home paths in configs"
}

test_prompt_has_no_git_drive() {
  assert_false "no git-drive in the prompt" grep -q git-drive "$REPO/home/.config/starship.toml"
}

run_tests
