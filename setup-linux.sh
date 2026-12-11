#!/usr/bin/env bash
#
# setup-linux.sh — one-command developer setup for Debian/Ubuntu Linux.
#
# Installs the common dev toolset from tools.txt via apt (adding the
# NodeSource repo for current Node.js LTS and the Microsoft repo for
# VS Code when those tools are missing) and installs the dotfiles in
# dotfiles/ (see README.md).
#
# Usage:
#   ./setup-linux.sh            # install everything (uses sudo where needed)
#   ./setup-linux.sh --dry-run  # print what would be done, change nothing
#   ./setup-linux.sh --skip-dotfiles
#   ./setup-linux.sh --help
#
# Safety: read this script before running it. It installs software with
# apt, adds third-party package repos (NodeSource, Microsoft) only when
# Node.js / VS Code are missing, adds your user to the "docker" group,
# and copies files into your home directory. Run it as your own user —
# it asks for sudo only for the package steps.

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
TOOLS_FILE="$SCRIPT_DIR/tools.txt"
DOTFILES_DIR="$SCRIPT_DIR/dotfiles"
MARKER="dev-setup aliases"
NODE_MAJOR=22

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

# --- 0. Distro check -----------------------------------------------------------
# Supported: Debian, Ubuntu, and Debian/Ubuntu derivatives (Linux Mint, Pop!_OS, ...).
if [ ! -f /etc/os-release ]; then
  echo "Error: cannot detect the Linux distribution (no /etc/os-release)." >&2
  echo "This script supports Debian, Ubuntu and derivatives only." >&2
  exit 1
fi
# shellcheck disable=SC1091
. /etc/os-release
case "${ID:-} ${ID_LIKE:-}" in
  *debian*|*ubuntu*)
    note "Detected distribution: ${PRETTY_NAME:-$ID}"
    ;;
  *)
    echo "Error: unsupported distribution: ${PRETTY_NAME:-${ID:-unknown}}." >&2
    echo "This script supports Debian, Ubuntu and derivatives only." >&2
    echo "See README.md for the manual install steps." >&2
    exit 1
    ;;
esac

# sudo is used for package steps when we are not root.
if [ "$(id -u)" -eq 0 ]; then
  SUDO=""
else
  if command_exists sudo; then
    SUDO="sudo"
  else
    echo "Error: this script needs sudo for package installation, but sudo is not installed." >&2
    echo "Install sudo first, or run the script as root." >&2
    exit 1
  fi
fi

# --- 1. Package lists ----------------------------------------------------------
run $SUDO apt-get update

# --- 2. Special repos (only when the tool is actually missing) -----------------
# Node.js LTS from NodeSource, so we get a current Node instead of the
# (often years-old) version shipped by the distro.
if ! command_exists node; then
  note "Node.js not found — adding the NodeSource Node.js $NODE_MAJOR.x repo."
  if [ "$DRY_RUN" = true ]; then
    echo "[dry-run] curl -fsSL https://deb.nodesource.com/setup_${NODE_MAJOR}.x | ${SUDO:+$SUDO -E} bash -"
  else
    curl -fsSL "https://deb.nodesource.com/setup_${NODE_MAJOR}.x" | ${SUDO:+$SUDO -E} bash -
  fi
fi

# VS Code from the official Microsoft repo.
if ! command_exists code; then
  if [ ! -f /etc/apt/sources.list.d/vscode.list ]; then
    note "VS Code not found — adding the Microsoft VS Code repo."
    if [ "$DRY_RUN" = true ]; then
      echo "[dry-run] curl -fsSL https://packages.microsoft.com/keys/microsoft.asc | ${SUDO:+$SUDO }gpg --dearmor -o /usr/share/keyrings/microsoft.gpg"
      echo "[dry-run] echo \"deb [arch=amd64 signed-by=/usr/share/keyrings/microsoft.gpg] https://packages.microsoft.com/repos/code stable main\" | ${SUDO:+$SUDO }tee /etc/apt/sources.list.d/vscode.list"
      echo "[dry-run] ${SUDO:+$SUDO }apt-get update"
    else
      curl -fsSL https://packages.microsoft.com/keys/microsoft.asc | $SUDO gpg --dearmor -o /usr/share/keyrings/microsoft.gpg
      echo "deb [arch=amd64 signed-by=/usr/share/keyrings/microsoft.gpg] https://packages.microsoft.com/repos/code stable main" | $SUDO tee /etc/apt/sources.list.d/vscode.list >/dev/null
      $SUDO apt-get update
    fi
  fi
fi

# --- 3. Tools from the shared list ----------------------------------------------
while IFS='|' read -r name _brew apt_pkg _winget check_cmd _notes || [ -n "$name" ]; do
  # Skip comments and blank lines.
  case "$name" in
    ''|\#*) continue ;;
  esac
  # On Debian/Ubuntu fd is installed as "fdfind" and bat as "batcat".
  case "$check_cmd" in
    fd)  check_cmd="fdfind" ;;
    bat) check_cmd="batcat" ;;
  esac
  if command_exists "$check_cmd"; then
    skip "$name"
    continue
  fi
  if [ "$apt_pkg" = "-" ]; then
    note "$name is not available via apt — skipping (install it manually, see README.md)."
    continue
  fi
  run $SUDO apt-get install -y "$apt_pkg"
done < "$TOOLS_FILE"

# Docker: let the current user run docker without sudo (takes effect at next login).
if command_exists docker && [ -n "${USER:-}" ] && [ "$(id -u)" -ne 0 ]; then
  if id -nG "$USER" | grep -qw docker; then
    note "User $USER is already in the docker group."
  else
    run $SUDO usermod -aG docker "$USER"
    note "Added $USER to the docker group — log out and back in for it to take effect."
  fi
fi

# --- 4. Dotfiles ------------------------------------------------------------------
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
  for rc in "$HOME/.bashrc" "$HOME/.zshrc"; do
    if [ ! -f "$rc" ]; then
      if [ "$rc" = "$HOME/.bashrc" ]; then
        # bash is the default shell on most Debian/Ubuntu systems.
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
  vscode_settings="$HOME/.config/Code/User/settings.json"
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
echo "Done. Restart your terminal (or run 'source ~/.bashrc') to pick up the new aliases."
echo "If you were added to the docker group, log out and back in before using docker."
