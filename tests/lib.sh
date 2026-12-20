# shellcheck shell=bash disable=SC2034
# Minimal test helpers. Source from a *-test.sh file, define test_* functions,
# then call run_tests.
REPO="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
_pass=0 _fail=0 _cleanup=()

_ok()  { _pass=$((_pass + 1)); }
_bad() { _fail=$((_fail + 1)); echo "  FAIL: $*"; }

assert_eq() {
  if [[ "$1" == "$2" ]]; then _ok; else _bad "$3: expected [$1], got [$2]"; fi
}
assert_true() {
  local msg=$1; shift
  if "$@" >/dev/null 2>&1; then _ok; else _bad "$msg"; fi
}
assert_false() {
  local msg=$1; shift
  if "$@" >/dev/null 2>&1; then _bad "$msg"; else _ok; fi
}
assert_contains() {
  if [[ "$2" == *"$1"* ]]; then _ok; else _bad "$3: [$1] not in output"; fi
}
assert_not_contains() {
  if [[ "$2" != *"$1"* ]]; then _ok; else _bad "$3: [$1] unexpectedly in output"; fi
}

# Fresh, empty HOME for one test; removed when the test file finishes.
mk_home() {
  HOME="$(mktemp -d)"
  export HOME
  _cleanup+=("$HOME")
}

run_tests() {
  local t
  for t in $(declare -F | awk '{print $3}' | grep '^test_'); do
    echo "- $t"
    ( "$t" ; echo "$_pass $_fail" > "$_tally.$t" )
  done
  for t in "$_tally".*; do read -r p f < "$t"; _pass=$((_pass + p)); _fail=$((_fail + f)); done
  rm -rf "$_tally".* "${_cleanup[@]}"
  echo "$(basename "$0"): $_pass passed, $_fail failed"
  [[ $_fail -eq 0 ]]
}
_tally="$(mktemp -u)"
