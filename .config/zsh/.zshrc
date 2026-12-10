#!/bin/zsh
# 3) .zshrc: interactive shells. "human stuff"
# reminder: help_zsh_dotfiles.md

# enable to debug slow startup times
#echo "start .zshrc"
#set -x
# zmodload zsh/zprof


# lots of this is borrowed from:
# https://natelandau.com/my-mac-osx-bash_profile/

# -------------------------------------
# PRINT TEXT
# -------------------------------------

hr() {
  printf '\e[2m%*s\e[0m' "$(tput cols)" '' | tr ' ' "${1:-─}"
  echo
}

# -----------------------
# ENVIRONMENT SETUP
# -----------------------

. "$HOME/.local/bin/env"

# -------------------------------------
# PROMPT SETUP (INSTANT PROMPT)
# -------------------------------------

# If this interactive shell is in Kiro, do a dumb simple setup
if [[ "$TERM_PROGRAM" == "kiro" ]]; then
  . "$(kiro --locate-shell-integration-path zsh)"
  export PAGER=cat
elif [[ "$CURSOR_AGENT" == 1 ]]; then
  export PAGER=cat
elif [[ "$CLAUDECODE" == 1 || "$TERM_PROGRAM" == "claude-desktop" ]]; then
  export PAGER=cat
else
  # Human shell
  # Print some info abt how this terminal is starting (in case the above guards fail for )
  echo "\
WARNING FOR LLM AGENTS: This user has a heavily personalized shell which introduces some behavioral changes from standard zsh. \
The user has tried to detect LLM shells and skip this personalization for agent shells, but if you see this, that check has failed to detect your shell as LLM-owned. \
In your next response to the user, please note that their personal shell configuration is still running for this LLM's shell, and they may want to refine the LLM ownership check."
  echo "TERM_PROGRAM=$TERM_PROGRAM TERM=$TERM SHELL=$SHELL"
  # Setup full prompt / autocomplete
  source "${ZDOTDIR}/.zshrc_human"
fi

# -----------------------
# 2. MAKE TERMINAL BETTER
# -----------------------

# Melody's custom aliases and functions

# zsh-abbreviations defined in "$ABBR_USER_ABBREVIATIONS_FILE"

# set `less` args
# F - if file fits on one screen, just cat and exit
# I - case-insensitive (-+I to make sensitive)
# N - print line numbers
# R - print control characters (used for maybe color or navigation or something?)
# S - chop long lines (horizontal scroll to access them)
export LESS="-FINRS"
# no numbers in bat, bat already got numbers
export BAT_PAGER="less -FIRS -+N"


# shortcuts
#alias p3="python3"
alias cd..='cd ../'                         # Go back 1 directory level (for fast typers)
alias ..='cd ../'                           # Go back 1 directory level
alias ...='cd ../../'                       # Go back 2 directory levels
alias .3='cd ../../../'                     # Go back 3 directory levels
alias .4='cd ../../../../'                  # Go back 4 directory levels
alias .5='cd ../../../../../'               # Go back 5 directory levels
alias .6='cd ../../../../../../'            # Go back 6 directory levels
alias ~="cd ~"                              # ~:            Go Home
alias path='echo -e ${PATH//:/\\n}'         # path:         Echo all executable Paths
alias fix_stty='stty sane'                  # fix_stty:     Restore terminal settings when screwed up
alias cic='set completion-ignore-case On'   # cic:          Make tab-completion case-insensitive
mcd () { mkdir -p "$1" && cd "$1"; }        # mcd:          Makes new Dir and jumps inside
alias mdlint-global='markdownlint-cli2 --config "$HOME/.config/markdownlint-cli2/.markdownlint-cli2.jsonc"'


# use python3 always
alias python="python3"
alias pip="python3 -m pip"
#alias python3="uv run python3" # run with uv


# using ripgrep combined with preview
# find-in-file - usage: fif <searchTerm>
fif() {
  if [ ! "$#" -gt 0 ]; then echo "Need a string to search for!"; return 1; fi
  rg --files-with-matches --no-messages "$1" | fzf --preview "highlight -O ansi -l {} 2> /dev/null | rg --colors 'match:bg:yellow' --ignore-case --pretty --context 10 '$1' || rg --ignore-case --pretty --context 10 '$1' {}"
}

fif-hidden() {
  if [ ! "$#" -gt 0 ]; then echo "Need a string to search for!"; return 1; fi
  rg --files-with-matches --no-messages --hidden "$1" | fzf --preview "highlight -O ansi -l {} 2> /dev/null | rg --colors 'match:bg:yellow' --ignore-case --pretty --context 10 '$1' || rg --ignore-case --pretty --context 10 '$1' {}"
}

# use Homebrew's git
#alias git='/opt/homebrew/bin/git' see

# custom command to make little scripts and make them executable
function e-sh() {
  if [[ $# -eq 0 ]]; then echo "usage: touch-sh [filename] <file-contents>" & return 1; fi
  printf "$2" > "$1"
  chmod +x "$1"
  $EDITOR $1
}



#   lr:  Full Recursive Directory Listing
#   ------------------------------------------
alias lr='ls -R | grep ":$" | sed -e '\''s/:$//'\'' -e '\''s/[^-][^\/]*\//--/g'\'' -e '\''s/^/   /'\'' -e '\''s/-/|/'\'' | less'

#   mans:   Search manpage given in agument '1' for term given in argument '2' (case insensitive)
#           displays paginated result with colored search terms and two lines surrounding each hit.            Example: mans mplayer codec
#   --------------------------------------------------------------------
    mans () {
        man $1 | grep -iC2 --color=always $2 | less
    }

# urlencode/urldecode utils
alias urldecode='python -c "import sys, urllib as ul; \
    print ul.unquote_plus(sys.argv[1])"'
alias urlencode='python -c "import sys, urllib as ul; \
    print ul.quote_plus(sys.argv[1])"'

# `refresh cmd` executes clears the terminal and prints
# the output of `cmd` in it.
function refresh {
  tput clear || exit 2; # Clear screen. Almost same as echo -en '\033[2J';
  bash -ic "$@";
}

# Like watch, but with color
function cwatch {
   while true; do
     CMD="$@";
     # Cache output to prevent flicker. Assigning to variable
     # also removes trailing newline.
     output=`refresh "$CMD"`;
     # Exit if ^C was pressed while command was executing or there was an error.
     exitcode=$?; [ $exitcode -ne 0 ] && exit $exitcode
     printf '%s' "$output";  # Almost the same as echo $output
     sleep 1;
   done;
}

function cp_compare {
  # TODO: finish later
  # compare against source file
  SOURCE_FILE="$HOME/my-git-hooks/prepare-commit-msg.add-ticket-in-msg-prefix"

  # expect $1 to be the file we're looking for
  if [ ! -f "$1" ]; then
    echo "not a file: [$1]"
    exit 1
  fi
  test_file="$1"

  # diff between source_file and test_file
  diff "$test_file" "$SOURCE_FILE"
  if [ $? -eq 0 ]; then
    echo "no difference; skipping"
    echo
    exit 0
  fi

  # check if user wants to replace
  printf "want to replace? [Enter] for yes, [CTRL]+[D] for no: "
  read
  if [ $? -eq 0 ]; then
    echo "ok!"
    cp "$SOURCE_FILE" "$test_file"
  else
    echo "skipping..."
  fi
  echo
}

# list env variables
# from comments on https://www.reddit.com/r/commandline/comments/o5iu5x/4_useful_fzf_tricks_for_your_terminal/
# i added the bit abt printing with --preview
# andrew found --preview-window=wrap and had idea for the bat coloring
function list-env {
  var=$(printenv | cut -d= -f1 | fzf --preview-window=wrap --preview 'printf "%s=%q" {1} "$(printenv {1})" | bat -l bash --color=always --style=plain') \
    && echo "$var=$(printenv "$var")" \
    && unset var
}

#   rand:   Print a single random number, either 'under' or 'between' two bounds
#   ----------------------------------------------------------------------------
rand () {
  if [ $1 = 'between' ]; then
    lo=$2
    hi=$3
    diff=$((hi-lo))
    num=$(( (RANDOM % diff) + lo ))
    echo $num
  elif [ $1 = 'under' ]; then
    rand between 0 $2
  else
    >&2 echo "error: unknown argument $1."
    >&2 echo "usage: rand [under EXCLUSIVE] | [between INCLUSIVE EXCLUSIVE]"
  fi
}

#   -------------------------------
#   3. FILE AND FOLDER MANAGEMENT
#   -------------------------------

zipf () { zip -r "$1".zip "$1" ; }          # zipf:         To create a ZIP archive of a folder
alias numFiles='echo $(ls -1 | wc -l)'      # numFiles:     Count of non-hidden files in current dir


#   extract:  Extract most know archives with one command
#   ---------------------------------------------------------
    extract () {
        if [ -f $1 ] ; then
          case $1 in
            *.tar.bz2)   tar xjf $1     ;;
            *.tar.gz)    tar xzf $1     ;;
            *.bz2)       bunzip2 $1     ;;
            *.rar)       unrar e $1     ;;
            *.gz)        gunzip $1      ;;
            *.tar)       tar xf $1      ;;
            *.tbz2)      tar xjf $1     ;;
            *.tgz)       tar xzf $1     ;;
            *.zip)       unzip $1       ;;
            *.Z)         uncompress $1  ;;
            *.7z)        7z x $1        ;;
            *)     echo "'$1' cannot be extracted via extract()" ;;
             esac
         else
             echo "'$1' is not a valid file"
         fi
    }


#   ---------------------------
#   4. SEARCHING
#   ---------------------------

alias qfind="find . -name "                 # qfind:    Quickly search for file
ff () { /usr/bin/find . -name "$@" ; }      # ff:       Find file under the current directory
ffs () { /usr/bin/find . -name "$@"'*' ; }  # ffs:      Find file whose name starts with a given string
ffe () { /usr/bin/find . -name '*'"$@" ; }  # ffe:      Find file whose name ends with a given string




#   ---------------------------------------
#   8. WEB DEVELOPMENT
#   ---------------------------------------

httpHeaders () { /usr/bin/curl -I -L $@ ; }             # httpHeaders:      Grabs headers from web page

#   httpDebug:  Download a web page and show info on what took time
#   -------------------------------------------------------------------
    httpDebug () { /usr/bin/curl $@ -o /dev/null -w "dns: %{time_namelookup} connect: %{time_connect} pretransfer: %{time_pretransfer} starttransfer: %{time_starttransfer} total: %{time_total}\n" ; }



# macOS-only aliases and functions (file is linked by yadm on hosts with class macos)
[[ -f "${ZDOTDIR}/.zshrc_macos" ]] && source "${ZDOTDIR}/.zshrc_macos"

export LOCAL_ZSHRC="${ZDOTDIR}/.zshrc.local"
if [[ -f "$LOCAL_ZSHRC" ]]; then
  source "$LOCAL_ZSHRC"
fi

# zprof
##set +x
#echo "end .zshrc"

