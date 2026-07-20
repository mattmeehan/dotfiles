#!/usr/bin/env bash
#
# This script will
# - Download and install Homebrew on macOS, and brew various formulae
# - Install system packages on Linux
# - Change default shell to zsh
# - Download and install Oh My Zsh
# - Symlink all `*.symlink` files into $HOME as dotfiles
# - Download & install vim-plug and then install plugins

set -x

# Are we on macOS or Linux?
OS=$(uname -s)
DOTFILES=$(pwd)

# macOS-specific
if [ "$OS" = "Darwin" ]; then
  # Install homebrew
  printf "\nInstalling Homebrew...\n"
  /bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)"
  # Install everything from the Brewfile (formulae, casks, VS Code extensions,
  # uv tools, npm globals)
  printf "\nInstalling from Brewfile...\n"
  brew bundle --file="$DOTFILES/brew/Brewfile"

# Linux specific
else
  # System packages
  printf "Add linux-specific instructions"
fi

printf "\nInstalling uv...\n"
if ! command -v uv >/dev/null 2>&1; then
	curl -LsSf https://astral.sh/uv/install.sh | sh
fi

printf "\nChanging shell to zsh...\n"
# NOTE: You may have to run the following:
#   sudo printf $(which zsh) >> /etc/shells`
chsh -s $(which zsh)

printf "\nInstalling oh-my-zsh...\n"
sh -c "$(curl -fsSL https://raw.githubusercontent.com/robbyrussell/oh-my-zsh/master/tools/install.sh)"
git clone --depth=1 https://github.com/romkatv/powerlevel10k.git ${ZSH_CUSTOM:-$HOME/.oh-my-zsh/custom}/themes/powerlevel10k


# Function to create symlink
create_symlink() {
    ln -sv "$SOURCE_FILE" "$LINK_FILE"
    echo "Symlink created from $SOURCE_FILE to $LINK_FILE."
}

# vscode
VSCODE_EXTENSIONS='./vscode/extensions.txt'
cat $VSCODE_EXTENSIONS | xargs -I % code --install-extension %
SOURCE_FILE="./vscode/settings.json"
LINK_FILE="$HOME/.vscode/settings.json"
create_symlink

printf "\nSymlinking '*.symlink' files...\n"
for SOURCE_FILE in $(find $(pwd) -name '*.symlink'); do
  LINK_FILE="$HOME/.$(basename ${SOURCE_FILE%.symlink})"
  # Check if the link file already exists
  if [ -e "$LINK_FILE" ]; then
    # Prompt the user for action
    read -p "$LINK_FILE already exists. Do you want to overwrite it? (y/n): " user_input
    if ["$user_input" = "y"]; then
	  rm $LINK_FILE
      create_symlink
    else
      echo "Operation cancelled."
    fi
  else
    create_symlink
  fi
done

# Karabiner
SOURCE_FILE="./config/karabiner"
LINK_FILE="$HOME/.config"
create_symlink

printf "\nDone!"
