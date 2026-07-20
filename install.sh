#!/usr/bin/env bash
#
# Bootstrap this machine from the dotfiles repo. Idempotent — safe to re-run.
#
# This script will:
# - Install Homebrew (macOS) and everything in brew/Brewfile
# - Install uv for Python management
# - Install oh-my-zsh + the powerlevel10k theme and make zsh the login shell
# - Symlink every *.symlink file into $HOME, plus VS Code, ipython, and
#   karabiner configs (backing up anything already there)

set -euo pipefail

# Resolve the repo root from this script's location so it works from any CWD.
DOTFILES="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
OS="$(uname -s)"

# Network steps (brew/curl/git) can fail behind a corporate proxy. Never let
# that abort the local setup (symlinks, shell) — warn and keep going.
FAILED_STEPS=()
warn() { echo "WARNING: $*" >&2; FAILED_STEPS+=("$*"); }

# Symlink $1 -> $2, backing up any existing real file/dir to a timestamped
# .bak and refreshing stale links. No-op if the correct link already exists.
link() {
  local src="$1" dst="$2"
  mkdir -p "$(dirname "$dst")"

  if [ -L "$dst" ] && [ "$(readlink "$dst")" = "$src" ]; then
    echo "✓ already linked: $dst"
    return
  fi

  if [ -L "$dst" ]; then
    # Stale/incorrect symlink — no data to preserve.
    rm "$dst"
  elif [ -e "$dst" ]; then
    local backup="$dst.bak.$(date +%Y%m%d%H%M%S)"
    mv "$dst" "$backup"
    echo "backed up: $dst -> $backup"
  fi

  ln -s "$src" "$dst"
  echo "linked: $dst -> $src"
}

# --- Packages -----------------------------------------------------------------

if [ "$OS" = "Darwin" ]; then
  if ! command -v brew >/dev/null 2>&1; then
    printf "\nInstalling Homebrew...\n"
    /bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)" \
      || warn "Homebrew install failed (network/proxy?)."
  fi
  # Make sure brew is on PATH for the rest of this run. A fresh install isn't
  # on PATH yet; check both the Apple Silicon and Intel prefixes.
  if ! command -v brew >/dev/null 2>&1; then
    for brew_bin in /opt/homebrew/bin/brew /usr/local/bin/brew; do
      [ -x "$brew_bin" ] && eval "$("$brew_bin" shellenv)" && break
    done
  fi

  if command -v brew >/dev/null 2>&1; then
    printf "\nInstalling from Brewfile (formulae, casks, VS Code extensions, uv tools, npm globals)...\n"
    # Disabling auto-update cuts network round-trips that 403 behind a proxy.
    # A failing entry warns but does not abort the rest of the setup.
    HOMEBREW_NO_AUTO_UPDATE=1 brew bundle --file="$DOTFILES/brew/Brewfile" \
      || warn "Some Brewfile entries failed. Re-run later: brew bundle --file=\"$DOTFILES/brew/Brewfile\""
  else
    warn "brew not available; skipped Brewfile."
  fi
else
  printf "\nLinux: add distro package installation here.\n"
fi

printf "\nInstalling uv...\n"
if ! command -v uv >/dev/null 2>&1; then
  curl -LsSf https://astral.sh/uv/install.sh | sh || warn "uv install failed (network/proxy?)."
fi

# --- Shell --------------------------------------------------------------------

printf "\nInstalling oh-my-zsh...\n"
if [ ! -d "$HOME/.oh-my-zsh" ]; then
  # --unattended: don't run zsh or change the shell (we handle chsh below).
  RUNZSH=no CHSH=no sh -c \
    "$(curl -fsSL https://raw.githubusercontent.com/ohmyzsh/ohmyzsh/master/tools/install.sh)" "" --unattended \
    || warn "oh-my-zsh install failed (network/proxy?)."
fi

P10K_DIR="${ZSH_CUSTOM:-$HOME/.oh-my-zsh/custom}/themes/powerlevel10k"
if [ ! -d "$P10K_DIR" ]; then
  git clone --depth=1 https://github.com/romkatv/powerlevel10k.git "$P10K_DIR" \
    || warn "powerlevel10k clone failed (network/proxy?)."
fi

printf "\nChanging login shell to zsh...\n"
ZSH_PATH="$(command -v zsh)"
if [ -n "$ZSH_PATH" ] && [ "$SHELL" != "$ZSH_PATH" ]; then
  # zsh must be listed in /etc/shells first.
  grep -qxF "$ZSH_PATH" /etc/shells || echo "$ZSH_PATH" | sudo tee -a /etc/shells >/dev/null
  chsh -s "$ZSH_PATH" || warn "chsh to zsh failed."
fi

# --- Symlinks -----------------------------------------------------------------

printf "\nSymlinking '*.symlink' files...\n"
while IFS= read -r -d '' src; do
  link "$src" "$HOME/.$(basename "${src%.symlink}")"
done < <(find "$DOTFILES" -name '*.symlink' -print0)

printf "\nSymlinking application configs...\n"
# VS Code user settings (macOS location). Extensions are installed via the Brewfile.
if [ "$OS" = "Darwin" ]; then
  link "$DOTFILES/vscode/settings.json" "$HOME/Library/Application Support/Code/User/settings.json"
fi
# IPython
link "$DOTFILES/ipython/profile_default/ipython_config.py" "$HOME/.ipython/profile_default/ipython_config.py"
# Karabiner
link "$DOTFILES/config/karabiner" "$HOME/.config/karabiner"

printf "\nSymlinks done.\n"

if [ "${#FAILED_STEPS[@]}" -gt 0 ]; then
  printf "\n⚠  Finished, but %d network step(s) failed (likely proxy/cert):\n" "${#FAILED_STEPS[@]}"
  printf '   - %s\n' "${FAILED_STEPS[@]}"
  printf "Fix connectivity, then re-run ./install.sh (it's idempotent) to retry just those.\n"
else
  printf "\nDone! Open a new terminal (or run 'exec zsh') to pick up the new shell.\n"
fi
