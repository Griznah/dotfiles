#!/bin/bash
# This script is used to setup dotfiles on a new system
# It can be used to backup existing dotfiles, install dependencies, deploy generic dotfiles and install zsh with personal configuration
# Author: Ole-Magnus Sæther aka Griznah - 2025-03-17

# Define variables
DOTFILES_DIR=$(CDPATH="" cd -- "$(dirname -- "${BASH_SOURCE[0]}")" >/dev/null && pwd) || exit 1
BACKUP_DIR="$HOME/dotfiles_backup"
GENERIC_CONFIG_FILES=("vimrc" "gitconfig") # Add your dotfiles here

# Function to create a backup of existing dotfiles
backup_generic_dotfiles() {
  echo "Creating backup of existing dotfiles..."
  mkdir -p "$BACKUP_DIR"
  for file in "${GENERIC_CONFIG_FILES[@]}"; do
    if [ -f "$HOME/.${file}" ]; then
      echo "Backing up .${file} to $BACKUP_DIR"
      cp "$HOME/.${file}" "$BACKUP_DIR/.${file}-$(date +%Y%m%d-%H%M%S)"
    fi
  done
  echo "Backup completed."
}

# Function to symlink a config file, moving any existing real file to the backup dir
link_config() {
  local src=$1 dst=$2
  if [ -e "$dst" ] && [ ! -L "$dst" ]; then
    mkdir -p "$BACKUP_DIR" || return 1
    mv -v "$dst" "$BACKUP_DIR/$(basename "$dst")-$(date +%Y%m%d-%H%M%S)" || return 1
  fi
  ln -sfn "$src" "$dst"
}

# Function to put an installed Homebrew on PATH
load_homebrew() {
  local brew_bin
  for brew_bin in /opt/homebrew/bin/brew /home/linuxbrew/.linuxbrew/bin/brew; do
    if [ -x "$brew_bin" ]; then
      eval "$("$brew_bin" shellenv bash)"
      return
    fi
  done
}

# Function to ensure Homebrew is installed
ensure_homebrew_installed() {
  load_homebrew
  if ! command -v brew &>/dev/null; then
    echo "Homebrew not found. Installing Homebrew..."
    /bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)"
    load_homebrew
  else
    echo "Homebrew is already installed."
  fi
}

# Function to install and setup zsh with personal configuration
install_zsh() {
  echo "Installing zsh..."
  load_homebrew
  # Check if zsh is installed
  if ! command -v zsh &>/dev/null; then
    echo "zsh not found. Installing zsh..."
    if ! command -v brew &>/dev/null; then
      echo "Homebrew is not installed. Please install Homebrew via dependencies choice and rerun this choice after."
      exit 1
    fi
    brew install -y zsh
  else
    echo "zsh is already installed."
  fi

  if [ -d "$HOME/.oh-my-zsh" ]; then
    echo "Oh My Zsh is already installed."
  else
    echo "Oh My Zsh is not installed."
    # Install oh-my-zsh
    sh -c "$(curl -fsSL https://raw.githubusercontent.com/ohmyzsh/ohmyzsh/master/tools/install.sh)" "" --unattended --keep-zshrc
    if [ ! -f "$HOME/.oh-my-zsh/oh-my-zsh.sh" ]; then
      echo "Oh My Zsh install failed."
      exit 1
    fi
  fi
  if [ ! -d "${ZSH_CUSTOM:-$HOME/.oh-my-zsh/custom}/themes/powerlevel10k" ]; then
    # Install Powerlevel10k theme
    git clone --depth=1 https://github.com/romkatv/powerlevel10k.git "${ZSH_CUSTOM:-$HOME/.oh-my-zsh/custom}"/themes/powerlevel10k
  fi
  # Define plugins to install
  ZSH_PLUGINS=(
    "zsh-users/zsh-autosuggestions"
    "zsh-users/zsh-syntax-highlighting"
    "zsh-users/zsh-completions"
  )
  # Install plugins if they do not already exist
  for plugin in "${ZSH_PLUGINS[@]}"; do
    plugin_name=$(basename "$plugin")
    plugin_dir="${ZSH_CUSTOM:-$HOME/.oh-my-zsh/custom}/plugins/$plugin_name"
    if [ ! -d "$plugin_dir" ]; then
    echo "Installing $plugin_name..."
    git clone "https://github.com/$plugin" "$plugin_dir"
    else
    echo "$plugin_name is already installed."
    fi
  done
  # link config files
  link_config "$DOTFILES_DIR"/shell/zshrc "$HOME"/.zshrc
  link_config "$DOTFILES_DIR"/shell/p10k.zsh "$HOME"/.p10k.zsh
  link_config "$DOTFILES_DIR"/shell/aliases.zsh "${ZSH_CUSTOM:-$HOME/.oh-my-zsh/custom}"/aliases.zsh
  # change default shell to zsh, but first check if it's a valid choice
  if ! grep -qxF "$(command -v zsh)" /etc/shells; then
    command -v zsh | sudo tee -a /etc/shells
  fi
  chsh -s "$(command -v zsh)"
  echo "zsh installed and configured."
}

# Function to deploy dotfiles
deploy_generic_dotfiles() {
  echo "Deploying dotfiles..."
  for file in "${GENERIC_CONFIG_FILES[@]}"; do
    if [ -f "$DOTFILES_DIR/$file" ]; then
      echo "Linking $file"
      link_config "$DOTFILES_DIR/$file" "$HOME/.${file}"
    else
      echo "Warning: $file not found in $DOTFILES_DIR"
    fi
  done
  if printf '%s\n' "${GENERIC_CONFIG_FILES[@]}" | grep -q "vimrc"; then
    if [ ! -d "$HOME/.vim/bundle/Vundle.vim" ]; then
      echo "Vundle.vim not found. Cloning Vundle.vim..."
      git clone https://github.com/VundleVim/Vundle.vim.git ~/.vim/bundle/Vundle.vim
      vim +PluginInstall +qall
    else
      echo "Vundle.vim already exists."
    fi
    if [ -d "$DOTFILES_DIR/vim" ]; then
      echo "Copy contents of .vim directory"
      cp -R "$DOTFILES_DIR"/vim/* "$HOME/.vim/"
    else
      echo "Warning: vim directory not found in $DOTFILES_DIR"
    fi
  fi
  echo "Dotfiles deployed."
}

# Function to install common software I use
install_common_software() {
  echo "Installing dependencies..."
  ensure_homebrew_installed
  # List of software to install
  SOFTWARE_LIST=("fzf" "zoxide" "eza" "bat" "gh" "pre-commit" "detect-secrets" "sops" "age" "jq" "yq" "sd" "fd" "ripgrep" "httpie" "ncdu" "duf")

  for software in "${SOFTWARE_LIST[@]}"; do
    if ! brew list "$software" &>/dev/null; then
      echo "$software not found. Installing $software..."
      brew install -y "$software"
    else
      echo "$software is already installed."
    fi
  done

  echo "Dependencies installed."
}

# Function to install Kubernetes-related tools
install_devops_tools() {
  echo "Installing Kubernetes tools..."
  ensure_homebrew_installed
  # List of Kubernetes tools to install
  devops_tools=("argocd" "kubectl" "kubectx" "helm" "talosctl" "kustomize" "ansible" "opentofu" "k9s")

  for tool in "${devops_tools[@]}"; do
    if ! brew list "$tool" &>/dev/null; then
      echo "$tool not found. Installing $tool..."
      brew install -y "$tool"
    else
      echo "$tool is already installed."
    fi
  done

  echo "Kubernetes tools installed."
}

# Main menu
main() {
  echo "Dotfiles Setup Script"
  echo "1) Backup existing dotfiles"
  echo "2) Install common software"
  echo "3) Deploy generic dotfiles (and some Vim plugins)"
  echo "4) Install and configure zsh"
  echo "8) Install Kubernetes tools"
  echo "9) Exit"
  read -rp "Choose an option: " choice

  case $choice in
    1) backup_generic_dotfiles ;;
    2) install_common_software ;;
    3) deploy_generic_dotfiles ;;
    4) install_zsh ;;
    8) install_devops_tools ;;
    9) echo "Exiting..."; exit 0 ;;
    *) echo "Invalid option"; main ;;
  esac
}

# Run the main menu
main
