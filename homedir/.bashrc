# ~/.bashrc: executed by bash(1) for non-login shells.
# shellcheck shell=bash
# see /usr/share/doc/bash/examples/startup-files (in the package bash-doc)
# for examples

# # For debugging this file:
# set -x

# If not running interactively, don't do anything:
if [ -z "$PS1" ]; then return; fi

# `nix-user-chroot`.
# Added before the `_pathadd`s to make sure user-bin is prioritized over nix-bin
# shellcheck source=/dev/null
if [ -e ~/.local/state/nix/profile/etc/profile.d/nix.sh ]; then . ~/.local/state/nix/profile/etc/profile.d/nix.sh; fi
# shellcheck source=/dev/null
if [ -e ~/.nix-profile/etc/profile.d/nix.sh ]; then . ~/.nix-profile/etc/profile.d/nix.sh; fi

# This duplicates the `.profile` code, currently.
# # http://superuser.com/questions/39751/add-directory-to-path-if-its-not-already-there
_pathadd() {
    if [ -d "$1" ] && [[ ":$PATH:" != *":$1:"* ]]; then
        PATH="$1:$PATH"
    fi
}
_pathadd "$HOME/.local/bin"
_pathadd "$HOME/.local/usr/bin"
_pathadd "$HOME/bin"

# Minor non-subprocessable conveniences.
# `|| return` is just for `shellcheck` `SC2164`.
realcd() { cd "$(realpath "$(pwd)")" || return; }

# ### Ensure PS1 prompt starts at the beginning of a line ###

# Two versions, for `CFG_ps_newline`.

# The `PROMPT_SP` version from `zsh`.
# The marker and the spaces after it take exactly one terminal line.
# From column 1, they stay on the current line, and the prompt overwrites them.
# From any other column, they wrap, and the prompt starts on the next line.
# The default marker is same as `zsh` uses `%` (`#` for root).
__ensure_newline_sp() {
    local marker="${BASHRC_TTY_MARKER:-}"

    if [[ ! -t 1 ]]; then return; fi  # only if stdout is tty
    if [[ -z $marker ]]; then
        if (( EUID == 0 )); then marker="#"; else marker="%"; fi
    fi
    if (( ${COLUMNS:-0} <= ${#marker} )); then return; fi  # unknown or unusable width

    # `\e[K` erases the marker and the spaces. In `zsh`, its line editor does that.
    printf '\e[1;7m%s\e[0m%*s\r\e[K' "$marker" "$(( COLUMNS - ${#marker} ))" ""
}

# The "cursor position report" version: asks the terminal for the cursor column.
# A reply that arrives after the `read` timeout (e.g. on slow SSH) gets something like `;1R` dumped in.
__ensure_newline_cpr() {
    local _row _prefix column read_status tty_settings

    if [[ ! -t 0 ]]; then return; fi  # only if stdin is tty
    if [[ ! -t 1 ]]; then return; fi  # only if stdout is tty

    # Canonical mode hides an unsubmitted keystroke from read's readiness check.
    # `-g` as in `--save` as in "dump the settings".
    tty_settings=$(stty -g) || return
    # disable canonical input processing "special characters: erase, kill, werase, rprnt"
    # "set 0 characters minimum for a completed read"
    stty -icanon min 0 time 0 || return
    IFS="" read -t 0
    # NOTE: input arriving after this command will not be handled.
    read_status=$?
    # Restore the settings.
    stty "$tty_settings"
    # Input pending. Ensure PS1 starts from a new line.
    if (( read_status == 0 )); then printf '\n%s\n' "${BASHRC_TTY_MARKER:-<<<}"; return; fi

    # Read the cursor position.
    # `-r`aw, `-s`ilent, `-d`elimiter `-t`imeout `-p`rompt
    IFS='[;' read -r -s -d R -t 0.25 -p $'\e[6n' _prefix _row column || return
    if [[ $column != 1 ]]; then printf '\n%s\n' "${BASHRC_TTY_MARKER:-<<<}"; fi
}

# # CFG and local overrides
CFG_ps_time="1"  # timestamp in PS. empty to disable
CFG_ps_ret="1"  # "$?" in PS. empty to disable
CFG_ps_u=""  # PS user color
CFG_ps_h=""  # PS host color
# Function that makes PS start on a new line. empty to disable
CFG_ps_newline="__ensure_newline_sp"  # or "__ensure_newline_cpr"
# shellcheck source=/dev/null
if [ -f ~/.bashrc_local ]; then . ~/.bashrc_local; fi
if [ -z "$CFG_ps_u" ]; then
    case "${USER:-$(id -un)}" in
        root)   CFG_ps_u="1;38;5;196" ;;  # PS user color: bold red
        hell)   CFG_ps_u="38;5;46" ;;     # PS user color: green
        *)      CFG_ps_u="38;5;250" ;;    # PS user color: light grey
    esac
fi
if [ -z "$CFG_ps_h" ]; then
    _p=(141 75 114 179 168 110 180 147)    # Unlisted hosts: a stable color picked from a hash of the name
    CFG_ps_h="38;5;${_p[$(( $(printf %s "${HOSTNAME:-$(hostname)}" | cksum | cut -d" " -f1) % ${#_p[@]} ))]}"
    unset _p
fi


# # don't put duplicate lines in the history. See bash(1) for more options
# export HISTCONTROL=ignoredups

if [ "${TERM_ACTUAL:-""}" == "rxvt-256color" ]; then
    export TERM="xterm-256color"
fi

# Check the window size after each command and, if necessary,
# update the values of LINES and COLUMNS
shopt -s checkwinsize

# LS_PARAMS="--time-style=long-iso"
LS_PARAMS="--time-style=iso"

# Enable color support of ls and also add handy aliases
if [ "$TERM" != "dumb" ]; then
    eval "$(dircolors -b)"
    LS_PARAMS="$LS_PARAMS --color=auto"
fi

alias ls="ls \$LS_PARAMS"
# Some more ls aliases
alias ll="ls -lAF"
alias l="ls -CAF"
alias grep="grep --color=auto"
alias fgrep="fgrep --color=auto"
alias egrep="egrep --color=auto"

# set variable identifying the chroot you work in (used in the prompt below)
if [ -z "${debian_chroot:-""}" ] && [ -r /etc/debian_chroot ]; then
    debian_chroot=$(cat /etc/debian_chroot)
fi

# # set a fancy prompt (non-color, unless we know we "want" color)
# case "$TERM" in
#     xterm-color)
# 	PS1='${debian_chroot:+($debian_chroot)}\[\033[01;32m\]\u@\h\[\033[00m\]:\[\033[01;34m\]\w\[\033[00m\]\$ '
# 	;;
#     *)
# 	PS1='${debian_chroot:+($debian_chroot)}\u@\h:\w\$ '
# 	;;
# esac

# # Comment in the above and uncomment this below for a color prompt
# PS1="${debian_chroot:+($debian_chroot)}\[\033[01;33m\]\u\[\033[00;37m\]@\[\033[00;32m\]\h\[\033[01;37m\]:\[\033[01;36m\]\w\[\033[01;37m\]\$ "

# Build PS1 and also have some color-sequences in variables.
c_start='\['
c_end='\]'
c_reset='\033[0m'
# "cf" as in "color, full sequence"
cf_reset="${c_start}${c_reset}${c_end}"
c_white_reset='\033[0;1;37m'
cf_white_reset="${c_start}${c_white_reset}${c_end}"
c_cyan='\033[1;36m'
PS1=""
PS1="${PS1}${debian_chroot:+($debian_chroot)}"
if [ $CFG_ps_time ]; then
    PS1="${PS1}${cf_white_reset}| \\D{%H%M%S} "
else
    PS1="${PS1}${cf_reset}"
fi
c_user="\\033[${CFG_ps_u}m"
PS1="${PS1}${c_start}${c_user}${c_end}\\u${cf_reset}"
c_host="\\033[${CFG_ps_h}m"
PS1="${PS1}@${c_start}${c_host}${c_end}\\h${cf_reset}"
PS1="${PS1}:${c_start}${c_cyan}${c_end}\\w${cf_reset}"
if [ $CFG_ps_ret ]; then PS1="${PS1}:\$?"; fi
PS1="${PS1}\\\$ "

# If this is an xterm set the title to user@host:dir
case "$TERM" in
    xterm*|rxvt*)
	PROMPT_COMMAND='echo -ne "\033]0;${USER}@${HOSTNAME}: ${PWD}\007"'
	;;
    *)
	;;
esac

# enable programmable completion features (you don't need to enable
# this, if it's already enabled in /etc/bash.bashrc and /etc/profiles
# sources /etc/bash.bashrc).
if [ -f /etc/bash_completion ]; then
    # shellcheck source=/dev/null
    . /etc/bash_completion
fi


# # cdargs (`cv`, `ca`, ...).
if [ -f /usr/share/doc/cdargs/examples/cdargs-bash.sh ]; then
    # shellcheck source=/dev/null
    . /usr/share/doc/cdargs/examples/cdargs-bash.sh
fi
if [ -f /usr/share/cdargs/cdargs-bash-completion.sh ]; then  # cygwin
    # shellcheck source=/dev/null
    . /usr/share/cdargs/cdargs-lib.sh
    # shellcheck source=/dev/null
    . /usr/share/cdargs/cdargs-alias.sh
    # shellcheck disable=SC2034  # used by `cdargs-bash-completion.sh`
    CDARGS_BASH_ALIASES="cv cdb"
    alias cv="cdb"
    # shellcheck source=/dev/null
    . /usr/share/cdargs/cdargs-bash-completion.sh
fi



# # History-keeping `cd`:
# # http://unix.stackexchange.com/questions/4290/
pushd() {
    if [ $# -eq 0 ]; then
      DIR="${HOME}"
    else
      DIR="$1"
    fi

    builtin pushd "${DIR}" > /dev/null || return
    dirs >&2
}
pushd_builtin() {
    builtin pushd > /dev/null || return
    dirs >&2
}
popd() {
    builtin popd > /dev/null || return
    dirs >&2
}
alias cd="pushd"
alias flip="pushd_builtin"


# export BROWSER="/usr/bin/x-www-browser"
# export EDITOR="jmacs"


# # Extra completions
complete -o filenames -F _command s-  # mscreenterm run cmd
# if [ -f ~/.local/bin/webtap.bash_completion ]; then . ~/.local/bin/webtap.bash_completion; fi


# # Bash-eternal-history
PROMPT_COMMAND="${PROMPT_COMMAND:+$PROMPT_COMMAND ; }"'echo $$ $USER "$(history 1)" >> ~/.bash_eternal_history'
# ...
shopt -s histappend
export HISTTIMEFORMAT="%Y-%m-%dT%H:%M:%S%z "
# export HISTFILE="/dev/null"

# # fixes 'echo "!"' problem.  Use interactive hotkeys for run-from-history.
set +o histexpand

# bind -r '\en'  # removes the binding for escape-n, but the reason if forgotten

# Ensure the prompt starts from the beginning of a line (see `CFG_ps_newline`).
# But not under `mc` (as it seems to break somehow).
if [ -n "$CFG_ps_newline" ] && [ -z "$MC_SID" ]; then
    PROMPT_COMMAND="${PROMPT_COMMAND:+$PROMPT_COMMAND ; }$CFG_ps_newline"
fi


# Fix for encfs/alike homedir problems.
if pwd | grep -q '^(unreachable)'; then
    echo "pwd: '$(pwd)'; \`cd\`..."
    # shellcheck disable=SC2164  # keep loading the rest of `.bashrc` even if it fails
    cd "$HOME"
fi

if [ -f ~/.virtualenv/bin/activate ]; then
    # shellcheck source=/dev/null
    . ~/.virtualenv/bin/activate
fi
export PYTHONBREAKPOINT=ipdb.set_trace

# # >>> conda initialize >>>
# # !! Contents within this block are managed by 'conda init' !!
# __conda_setup="$("$HOME/miniconda3/bin/conda" shell.bash hook 2> /dev/null)"
# if [ $? -eq 0 ]; then
#     eval "$__conda_setup"
# else
#     if [ -f "$HOME/miniconda3/etc/profile.d/conda.sh" ]; then
#         . "$HOME/miniconda3/etc/profile.d/conda.sh"
#     else
#         export PATH="$HOME/miniconda3/bin:$PATH"
#     fi
# fi
# unset __conda_setup
# # <<< conda initialize <<<

# fnm (nodejs version manager)
if [ -f "$HOME/.fnm/fnm" ]; then
    _pathadd "$HOME/.fnm"
    eval "$(fnm env)"
fi

# Transition compat for broken debian packages' bash completion
if ! command -v _split_longopt >/dev/null; then _split_longopt() { _comp__split_longopt "$@"; }; fi

true
