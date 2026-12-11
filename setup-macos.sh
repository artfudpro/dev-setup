#!/usr/bin/env bash
#
# setup-macos.sh — one-command developer setup for macOS.
#
# Installs the common dev toolset from tools.txt via Homebrew (installing
# Homebrew itself first if it is missing) and installs the dotfiles in
# dotfiles/ (see README.md).
#
# Usage:
#   ./setup-macos.sh            # install everything
#   ./setup-macos.sh --dry-run  # print what would be done, change nothing
#   ./setup-macos.sh --skip-dotfiles
#   ./setup-macos.sh --help
#
# Safety: read this script before running it. It installs software with
# Homebrew and copies files into your home directory. It never touches
# system files outside Homebrew's normal locations.

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
TOOLS_FILE="$SCRIPT_DIR/tools.txt"
DOTFILES_DIR="$SCRIPT_DIR/dotfiles"
MARKER="dev-setup aliases"

DRY_RUN=false
SKIP_DOTFILES=false

usage() {
  echo "Usage: $0 [--dry-run] [--skip-dotfiles] [--help]"
  echo ""
  echo "  --dry-run        Print every action without installing or changing anything."
  echo "  --skip-dotfiles  Install tools only; do not touch shell config or dotfiles."
  echo "  --help           Show this help."
}

while [ $# -gt 0 ]; do
  case "$1" in
    --dry-run)      DRY_RUN=true; shift ;;
    --skip-dotfiles) SKIP_DOTFILES=true; shift ;;
    --help|-h)      usage; exit 0 ;;
    *) echo "Unknown option: $1" >&2; usage >&2; exit 1 ;;
  esac
done

# run CMD... — execute a command, or just print it in dry-run mode.
run() {
  if [ "$DRY_RUN" = true ]; then
    echo "[dry-run] $*"
  else
    echo "[run] $*"
    "$@"
  fi
}

command_exists() { command -v "$1" >/dev/null 2>&1; }

note() { echo "[note] $*"; }
skip() { echo "[skip] $* (already installed)"; }

if [ ! -f "$TOOLS_FILE" ]; then
  echo "Error: shared tool list not found: $TOOLS_FILE" >&2
  exit 1
fi

# --- 1. Homebrew -------------------------------------------------------------
if command_exists brew; then
  note "Homebrew is already installed: $(brew --version | head -n 1)"
else
  echo "Homebrew is not installed. Installing it from https://brew.sh ..."
  if [ "$DRY_RUN" = true ]; then
    echo "[dry-run] /bin/bash -c \"\$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)\""
  else
    /bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)"
  fi
fi

# Make brew available in this shell if the installer just put it in the
# standard Apple Silicon / Intel locations.
for brew_path in /opt/homebrew/bin/brew /usr/local/bin/brew; do
  if [ -x "$brew_path" ] && ! command_exists brew; then
    eval "$("$brew_path" shellenv)"
  fi
done

if [ "$DRY_RUN" = true ]; then
  echo "[dry-run] brew update"
else
  run brew update
fi

# --- 2. Tools from the shared list -------------------------------------------
while IFS='|' read -r name brew_pkg _apt _winget check_cmd _notes || [ -n "$name" ]; do
  # Skip comments and blank lines.
  case "$name" in
    ''|\#*) continue ;;
  esac
  # On Debian/Ubuntu fd is "fdfind" and bat is "batcat"; on macOS the
  # check command is the same as the tool name, so normalise here.
  case "$check_cmd" in
    fdfind) check_cmd="fd" ;;
    batcat) check_cmd="bat" ;;
  esac
  if command_exists "$check_cmd"; then
    skip "$name"
    continue
  fi
  case "$brew_pkg" in
    cask:*)
      run brew install --cask "${brew_pkg#cask:}"
      ;;
    *)
      run brew install "$brew_pkg"
      ;;
  esac
done < "$TOOLS_FILE"

# --- 3. Dotfiles ---------------------------------------------------------------
install_dotfiles() {
  echo "Installing dotfiles from $DOTFILES_DIR ..."

  # .gitconfig — never overwrite an existing one.
  if [ -f "$HOME/.gitconfig" ]; then
    note "~/.gitconfig already exists — leaving it alone (merge dotfiles/.gitconfig by hand if you want these settings)."
  else
    if [ "$DRY_RUN" = true ]; then
      echo "[dry-run] cp $DOTFILES_DIR/.gitconfig $HOME/.gitconfig  (remember to edit the [user] name/email placeholders)"
    else
      cp "$DOTFILES_DIR/.gitconfig" "$HOME/.gitconfig"
      echo "[done] Installed ~/.gitconfig — edit the [user] name/email placeholders."
    fi
  fi

  # Shell aliases — append once, guarded by the marker comment.
  for rc in "$HOME/.zshrc" "$HOME/.bashrc"; do
    if [ ! -f "$rc" ]; then
      if [ "$rc" = "$HOME/.zshrc" ]; then
        # zsh is the default macOS shell, so create its rc file if needed.
        if [ "$DRY_RUN" = true ]; then
          echo "[dry-run] touch $rc"
        else
          touch "$rc"
        fi
      else
        continue
      fi
    fi
    if grep -q "$MARKER" "$rc" 2>/dev/null; then
      note "Aliases already present in $rc — skipping."
    else
      if [ "$DRY_RUN" = true ]; then
        echo "[dry-run] append dotfiles/aliases.sh to $rc"
      else
        {
          echo ""
          cat "$DOTFILES_DIR/aliases.sh"
        } >> "$rc"
        echo "[done] Appended aliases to $rc"
      fi
    fi
  done

  # VS Code settings — never overwrite an existing file.
  vscode_settings="$HOME/Library/Application Support/Code/User/settings.json"
  if [ -f "$vscode_settings" ]; then
    note "VS Code settings.json already exists — leaving it alone."
  else
    if [ "$DRY_RUN" = true ]; then
      echo "[dry-run] mkdir -p \"$(dirname "$vscode_settings")\" && cp $DOTFILES_DIR/vscode-settings.json \"$vscode_settings\""
    else
      mkdir -p "$(dirname "$vscode_settings")"
      cp "$DOTFILES_DIR/vscode-settings.json" "$vscode_settings"
      echo "[done] Installed VS Code settings."
    fi
  fi
}

if [ "$SKIP_DOTFILES" = true ]; then
  note "Skipping dotfiles (--skip-dotfiles)."
else
  install_dotfiles
fi

echo ""
echo "Done. Restart your terminal (or run 'source ~/.zshrc') to pick up the new aliases."
echo "If Docker Desktop was installed, open it once to finish its first-run setup."
