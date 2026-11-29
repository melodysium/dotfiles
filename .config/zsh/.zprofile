#!/bin/zsh
# 2) .zprofile: for login shells. (first user shell)
# use sparingly

# enable to debug slow startup times
#set -x
#echo "start .zprofile"

# 2026-09-24: always load .zpath here in login shells. companion to non-login loader in .zshenv.
# 2026-11-16: clear the (exported) guard first. apps like VS Code capture env from a login shell, then start terminals
# as `zsh -l` with that env, guard included. /etc/zprofile's path_helper has just put system dirs first, so a skipped
# .zpath leaves /usr/bin/python3 ahead of homebrew's. a login shell never ran .zpath from .zshenv, so this can't double-run.
unset ZPATH_HAS_ALREADY_RUN
source "${ZDOTDIR}/.zpath"

##set +x
#echo "end .zprofile"

