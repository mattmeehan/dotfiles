#!/usr/bin/env bash
#
# Remove the symlinks created by install.sh (only if they still point back
# into this repo — never touches unrelated files).

set -euo pipefail

DOTFILES="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

# Remove $1 if it is a symlink pointing at $2.
unlink_if_ours() {
  local dst="$1" src="$2"
  if [ "$(readlink "$dst" 2>/dev/null)" = "$src" ]; then
    echo "removing: $dst -> $src"
    rm "$dst"
  fi
}

# *.symlink dotfiles
while IFS= read -r -d '' src; do
  unlink_if_ours "$HOME/.$(basename "${src%.symlink}")" "$src"
done < <(find "$DOTFILES" -name '*.symlink' -print0)

# Application configs (must mirror install.sh)
unlink_if_ours "$HOME/Library/Application Support/Code/User/settings.json" "$DOTFILES/vscode/settings.json"
unlink_if_ours "$HOME/.ipython/profile_default/ipython_config.py" "$DOTFILES/ipython/profile_default/ipython_config.py"
unlink_if_ours "$HOME/.config/karabiner" "$DOTFILES/config/karabiner"
