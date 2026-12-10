# Setup fzf: completion and key bindings (needs fzf >= 0.48, which can print its own setup)
command -v fzf >/dev/null || return 0
source <(fzf --zsh)
