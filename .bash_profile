# The following lines were added by Docker Desktop to add commands to your PATH.
export PATH="$PATH:$HOME/.docker/bin"
# End of Docker Desktop section.


# echo "hello from .bash_profile!"
[ -f "$HOME/.cargo/env" ] && . "$HOME/.cargo/env"
[ -f "$HOME/.local/bin/env" ] && . "$HOME/.local/bin/env"

# login shells (e.g. ssh) read this file instead of .bashrc, so pull it in
[ -f "$HOME/.bashrc" ] && . "$HOME/.bashrc"

export BASH_PROFILE_LOCAL="$HOME/.bash_profile.local"
if [[ -f "$BASH_PROFILE_LOCAL" ]]; then
  source "$BASH_PROFILE_LOCAL"
fi
