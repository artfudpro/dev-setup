# dev-setup shell aliases — snippet for ~/.bashrc and/or ~/.zshrc.
#
# The setup scripts append this file (between the marker comments)
# to your shell rc file if the marker is not already there, so running
# the setup twice does not duplicate it. You can also copy it by hand.
#
# >>> dev-setup aliases >>>
# Navigation and listings
alias ll='ls -lah'
alias la='ls -A'
alias ..='cd ..'
alias ...='cd ../..'

# Git shortcuts
alias gs='git status --short --branch'
alias ga='git add'
alias gc='git commit'
alias gp='git push'
alias gl='git log --oneline --graph --decorate --all'
alias gd='git diff'

# Safety nets: confirm before overwriting / deleting
alias cp='cp -i'
alias mv='mv -i'
alias rm='rm -i'

# Make a directory and cd into it
mkcd() {
  mkdir -p "$1" && cd "$1" || return 1
}

# Show the local IP address (macOS and Linux)
myip() {
  if command -v ip >/dev/null 2>&1; then
    ip -brief address show | awk '$2 == "UP" {print $3}'
  else
    ifconfig | awk '/inet / && $2 != "127.0.0.1" {print $2}'
  fi
}
# <<< dev-setup aliases <<<
