[ -f "$HOME/.config/zsh/.fzf.bash" ] && source "$HOME/.config/zsh/.fzf.bash"

[ -f "$HOME/.cargo/env" ] && . "$HOME/.cargo/env"
[ -f "$HOME/.local/bin/env" ] && . "$HOME/.local/bin/env"

[ -x /opt/homebrew/bin/brew ] && eval "$(/opt/homebrew/bin/brew shellenv)"


# nvm/npm setup
export NVM_DIR="$HOME/.nvm"
[ -s "$NVM_DIR/nvm.sh" ] && \. "$NVM_DIR/nvm.sh"  # This loads nvm

export BASHRC_LOCAL="$HOME/.bashrc.local"
if [[ -f "$BASHRC_LOCAL" ]]; then
  source "$BASHRC_LOCAL"
fi
