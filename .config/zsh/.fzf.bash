# Setup fzf: completion and key bindings (needs fzf >= 0.48 and bash >= 4)
command -v fzf >/dev/null || return 0
(( BASH_VERSINFO[0] >= 4 )) || return 0
eval "$(fzf --bash)"
