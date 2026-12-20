#!/usr/bin/env bash
# Link every file under home/ into $HOME (files only, never directories).
# Files ending in .example are copied once to their name without the suffix.
# copy/ also mirrors $HOME, but its files are copied (mode 0644): COSMIC
# replaces its files when saving, and ssh rejects a config whose repo file
# git may leave group-writable.
#
#   ./install.sh          link, backing up real files to <file>.bak
#   ./install.sh --check  report missing links and links that became files
set -euo pipefail

REPO="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
check=false
[[ "${1:-}" == "--check" ]] && check=true

backup() {
  local target=$1 bak="$1.bak"
  [[ -e "$bak" || -L "$bak" ]] && bak="$bak.$(date +%s)"
  mv "$target" "$bak"
  echo "backed up $target -> $bak"
}

link() {
  local src=$1 target=$2
  [[ -L "$target" && "$(readlink "$target")" == "$src" ]] && return
  if $check; then
    if [[ -L "$target" ]]; then echo "wrong link ${target#"$HOME"/}"
    elif [[ -e "$target" ]]; then echo "real file ${target#"$HOME"/}"
    else echo "missing ${target#"$HOME"/}"; fi
    bad=1
    return
  fi
  mkdir -p "$(dirname "$target")"
  [[ -e "$target" || -L "$target" ]] && backup "$target"
  ln -s "$src" "$target"
  echo "linked $target"
}

copy() {
  local src=$1 target=$2
  cmp -s "$src" "$target" && return
  if $check; then echo "differs ${target#"$HOME"/}"; bad=1; return; fi
  mkdir -p "$(dirname "$target")"
  [[ -e "$target" || -L "$target" ]] && backup "$target"
  install -m 0644 "$src" "$target"
  echo "copied $target"
}

bad=0
while IFS= read -r -d '' f; do
  rel=${f#"$REPO/home/"}
  if [[ "$rel" == *.example ]]; then
    target="$HOME/${rel%.example}"
    if [[ ! -e "$target" ]] && ! $check; then
      mkdir -p "$(dirname "$target")"
      # Local files may hold private data; ssh also rejects group-writable ones.
      install -m 0600 "$f" "$target"
      echo "created $target from example"
    fi
  else
    link "$f" "$HOME/$rel"
  fi
done < <(find "$REPO/home" -type f -print0 | sort -z)

while IFS= read -r -d '' f; do
  copy "$f" "$HOME/${f#"$REPO/copy/"}"
done < <(find "$REPO/copy" -type f -print0 | sort -z)

if ! $check && [[ -d "$HOME/.ssh" ]]; then
  chmod 0700 "$HOME/.ssh"
fi

exit "$bad"
