#!/usr/bin/env bash
# shellcheck source=tests/lib.sh
source "$(dirname "$0")/lib.sh"

# Run a bash snippet with setup.sh's functions loaded (nothing is executed).
sx() { bash -c "source '$REPO/setup.sh' --source-only; $1" 2>&1; }

test_sections_default() {
  local out; out=$(sx sections)
  assert_contains apt_packages "$out" "default has apt"
  assert_contains login_shell "$out" "default changes the shell"
  assert_not_contains user_packages "$out" "default has no user packages"
}

test_sections_no_sudo() {
  local out; out=$(NO_SUDO=1 sx sections)
  assert_not_contains apt_packages "$out" "no apt"
  assert_not_contains login_shell "$out" "no shell change"
  assert_eq "cargo_tools user_packages" "$(grep -A1 -x cargo_tools <<<"$out" | tr '\n' ' ' | sed 's/ $//')" "user packages after cargo"
}

# Every section stubbed to print its name, then main with the given args.
main_with() {
  sx "for s in \"\${SECTIONS[@]}\" user_packages; do eval \"\$s() { echo \$s; }\"; done; main $1" | grep -v -e '^$' -e '^Done'
}

test_no_sudo_flag() {
  assert_eq rust "$(main_with '--no-sudo rust')" "named sections only"
  local out; out=$(main_with --no-sudo)
  assert_contains user_packages "$out" "flag switches to user packages"
  assert_not_contains apt_packages "$out" "flag skips apt"
  assert_contains apt_packages "$(main_with '')" "no flag keeps apt"
}

# shellcheck disable=SC2016 # snippets expand inside sx, not here
test_missing_apt() {
  assert_eq jq "$(sx 'have() { false; }; dpkg() { [[ $2 != jq && $2 != alacritty ]]; }; missing_apt')" "only non-desktop packages"
  assert_eq "" "$(sx 'dpkg() { true; }; missing_apt')" "nothing missing"
  assert_eq "" "$(sx 'have() { [[ $1 == direnv || $1 == fd ]]; }; dpkg() { [[ $2 != direnv && $2 != fd-find ]]; }; missing_apt')" "tools already in ~ are not asked for"
}

# shellcheck disable=SC2016
test_release_url_token() {
  local stub='curl() { echo "$*" >&2; echo "{\"assets\":[]}"; }; have() { false; };'
  assert_contains "Authorization: Bearer t0k" "$(GH_TOKEN=t0k sx "$stub release_url a/b x" 2>&1)" "GH_TOKEN sent"
  assert_not_contains "Authorization" "$(env -u GH_TOKEN -u GITHUB_TOKEN bash -c "source '$REPO/setup.sh' --source-only; $stub release_url a/b x" 2>&1)" "no token, no header"
  assert_contains "Bearer g1" "$(env -u GH_TOKEN -u GITHUB_TOKEN bash -c "source '$REPO/setup.sh' --source-only; $stub have() { true; }; gh() { echo g1; }; release_url a/b x" 2>&1)" "token from gh"
}

test_release_lookup_failure_names_repo() {
  local out; out=$(sx 'curl() { return 22; }; have() { false; }; install_release_bin direnv/direnv direnv')
  assert_contains "direnv/direnv" "$out" "error names the repo"
}

# shellcheck disable=SC2016
test_gh_settings_without_gh() {
  local out; out=$(sx 'have() { [[ $1 != gh ]]; }; gh() { echo CALLED; }; gh_settings; echo after')
  assert_not_contains CALLED "$out" "gh not called"
  assert_contains after "$out" "setup continues"
}

test_user_packages() {
  local stubs='install_release_bin() { echo "IRB $*"; }; cargo() { echo "CARGO $*"; }; dpkg() { true; };'
  local out; out=$(sx "$stubs have() { false; }; user_packages")
  assert_contains "IRB direnv/direnv direnv" "$out" "direnv from release"
  assert_contains "IRB koalaman/shellcheck shellcheck" "$out" "shellcheck from release"
  assert_contains "CARGO install --locked fd-find" "$out" "fd from cargo"
  assert_contains "apt packages: all present" "$out" "report"
  out=$(sx "$stubs have() { true; }; user_packages")
  assert_not_contains IRB "$out" "nothing to install"
  assert_not_contains CARGO "$out" "nothing to build"
  out=$(sx "$stubs have() { [[ \$1 != jq ]]; }; dpkg() { [[ \$2 != jq ]]; }; user_packages")
  assert_contains "ask an admin for: sudo apt-get install jq" "$out" "missing apt reported"
}

test_binaries() {
  local stubs='install_release_bin() { echo "IRB $*"; };'
  local out; out=$(sx "$stubs have() { false; }; binaries")
  assert_contains "IRB go-task/task task" "$out" "task from release"
  out=$(sx "$stubs have() { true; }; binaries")
  assert_not_contains IRB "$out" "nothing to install"
}

test_release_raw_binary() {
  local t; t=$(mktemp -d); _cleanup+=("$t")
  printf '#!/bin/sh\necho raw\n' > "$t/direnv.linux-amd64"
  sx "BIN=$t/bin; release_url() { echo file://$t/direnv.linux-amd64; }; install_release_bin direnv/direnv direnv" >/dev/null
  assert_eq raw "$("$t/bin/direnv" 2>&1)" "raw binary installed and executable"
}

test_release_archive_xz() {
  local t; t=$(mktemp -d); _cleanup+=("$t")
  mkdir -p "$t/src/shellcheck-v1"
  printf '#!/bin/sh\necho xz\n' > "$t/src/shellcheck-v1/shellcheck"; chmod +x "$t/src/shellcheck-v1/shellcheck"
  tar -cJf "$t/sc.linux.x86_64.tar.xz" -C "$t/src" shellcheck-v1
  sx "BIN=$t/bin; release_url() { echo file://$t/sc.linux.x86_64.tar.xz; }; install_release_bin koalaman/shellcheck shellcheck" >/dev/null
  assert_eq xz "$("$t/bin/shellcheck" 2>&1)" "binary from .tar.xz"
}

test_release_failed_download() {
  local t; t=$(mktemp -d); _cleanup+=("$t")
  assert_false "fails" sx "BIN=$t/bin; release_url() { echo file:///nonexistent/x; }; install_release_bin direnv/direnv direnv"
  assert_false "no binary left" test -e "$t/bin/direnv"
}

test_missing_apt_knows_command_names() {
  # shellcheck disable=SC2016 # expands inside sx
  assert_eq "" "$(sx 'dpkg() { [[ $2 != python3-pylsp && $2 != bind9-dnsutils ]]; }; have() { [[ $1 == pylsp || $1 == dig ]]; }; missing_apt')" "pylsp and dig count as present"
}

# shellcheck disable=SC2016 # expands in the stub or the shell under test
test_apt_has_config_tools() {
  local p out; out=$(sx 'echo "${APT_PACKAGES[*]}"')
  for p in lldb python3-pylsp bind9-dnsutils; do assert_contains " $p " " $out " "apt has $p"; done
}

test_link_lldb_dap() {
  local t; t=$(mktemp -d); _cleanup+=("$t")
  touch "$t/lldb-dap-9" "$t/lldb-dap-18"
  sx "BIN=$t/bin; have() { false; }; link_lldb_dap $t" >/dev/null
  assert_eq "$t/lldb-dap-18" "$(readlink "$t/bin/lldb-dap")" "newest version linked"
  assert_true "no lldb is fine" sx "BIN=$t/bin2; have() { false; }; link_lldb_dap $t/none"
  assert_false "nothing linked without lldb" test -L "$t/bin2/lldb-dap"
}

test_fonts() {
  local t; t=$(mktemp -d); _cleanup+=("$t")
  echo ttf > "$t/F.ttf"; tar -cJf "$t/f.tar.xz" -C "$t" F.ttf
  sx "HOME=$t; fc-list() { :; }; fc-cache() { :; }; curl() { cat $t/f.tar.xz; }; fonts" >/dev/null
  assert_eq ttf "$(cat "$t/.local/share/fonts/JetBrainsMonoNerdFont/F.ttf" 2>/dev/null)" "font unpacked"
  assert_not_contains CURL "$(sx 'fc-list() { echo x; }; curl() { echo CURL; }; fonts')" "installed font kept"
  assert_contains fonts "$(sx sections)" "default installs fonts"
  assert_not_contains fonts "$(NO_SUDO=1 sx sections)" "no fonts on a remote"
}

test_update_binaries() {
  local t; t=$(mktemp -d); _cleanup+=("$t")
  touch "$t/fzf"; chmod +x "$t/fzf"
  local out; out=$(sx "BIN=$t; install_release_bin() { echo \"IRB \$*\"; }; update_binaries")
  assert_contains "IRB junegunn/fzf fzf" "$out" "installed binary updated"
  assert_not_contains "IRB jesseduffield/lazygit" "$out" "binary outside BIN not installed"
  assert_not_contains update_binaries "$(sx sections)" "only runs when named"
}

run_tests
