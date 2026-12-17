# ~/.bashrc: executed by bash(1) for non-login shells.

case $- in
    *i*) ;;
      *) return;;
esac

# ── History ──────────────────────────────────────────────
HISTCONTROL=ignoreboth
shopt -s histappend
HISTSIZE=5000
HISTFILESIZE=10000

# ── Shell options ────────────────────────────────────────
shopt -s checkwinsize

# ── PATH & default editor ────────────────────────────────
export PATH="$HOME/.local/bin:$PATH"
export EDITOR=nvim
export VISUAL=nvim

# ── Debian chroot label ──────────────────────────────────
if [ -z "${debian_chroot:-}" ] && [ -r /etc/debian_chroot ]; then
    debian_chroot=$(cat /etc/debian_chroot)
fi

# ── Dircolors (rendered by set-theme into ~/.dircolors) ──────
if [ -x /usr/bin/dircolors ]; then
    if [ -f "$HOME/.dircolors" ]; then
        eval "$(dircolors "$HOME/.dircolors")"
    else
        eval "$(dircolors -b)"
    fi

    alias ls='ls --color=auto'
    alias dir='dir --color=auto'
    alias vdir='vdir --color=auto'
    alias grep='grep --color=auto'
    alias fgrep='fgrep --color=auto'
    alias egrep='egrep --color=auto'
fi

# ── General aliases ──────────────────────────────────────
alias l='ls -l'
if command -v eza &>/dev/null; then
    unalias ll la lt 2>/dev/null || true
    _eza_icon_flag() {
        if [[ -f "$HOME/.config/dotfiles-starship-template" && "$(<"$HOME/.config/dotfiles-starship-template")" == "nonerd" ]]; then
            printf '%s' '--classify=auto'
        else
            printf '%s' '--icons=auto'
        fi
    }
    function ll { eza -la "$(_eza_icon_flag)" --git --git-repos --group-directories-first "$@"; }
    function la { eza -a "$(_eza_icon_flag)" --git --group-directories-first "$@"; }
    function lt { eza --tree --level=2 "$(_eza_icon_flag)" --git --group-directories-first "$@"; }
else
    alias ll='ls -lart'
fi
alias nv='nvim'
alias vi='nvim'
alias vim='nvim'
export EDITOR='nvim'
export VISUAL='nvim'

# ── Git aliases ──────────────────────────────────────────
alias gs='git status'
alias gd='git diff'
alias gvd='git d'
alias ga='git add'
alias gc='git commit -m'
alias gk='git checkout'
alias lg='lazygit'

# ── Tech stack aliases ───────────────────────────────────
alias k='kubectl'
alias tf='terraform'
alias dc='docker compose'
alias activate='source .venv/bin/activate'

# ── Theme switcher (lazy-loaded from ~/.config/dotfiles-theme.sh) ────────
DOTFILES_DIR="/usr/local/share/dotfiles"

_dotfiles_load_theme_cli() {
    local helper="$HOME/.config/dotfiles-theme.sh"
    [[ -f "$helper" ]] || helper="${DOTFILES_DIR:-}/src/theme.sh"
    if [[ ! -f "$helper" ]]; then
        if [[ -t 2 ]]; then printf '\033[0;31mERROR:\033[0m dotfiles: theme CLI not found (%s)\n' "$helper" >&2; else printf 'ERROR: dotfiles: theme CLI not found (%s)\n' "$helper" >&2; fi
        return 1
    fi
    source "$helper"
}

set-theme() { _dotfiles_load_theme_cli && set-theme "$@"; }
get-theme() { _dotfiles_load_theme_cli && get-theme "$@"; }

# ── Bash completion ──────────────────────────────────────
if [ -f ~/.bash_aliases ]; then
    . ~/.bash_aliases
fi

if ! shopt -oq posix; then
    if [ -f /usr/share/bash-completion/bash_completion ]; then
        . /usr/share/bash-completion/bash_completion
    elif [ -f /etc/bash_completion ]; then
        . /etc/bash_completion
    fi
fi

# ── fzf key bindings (Ctrl+R history, Ctrl+T file picker) ────
if command -v fzf &>/dev/null; then
    export FZF_DEFAULT_OPTS="${FZF_DEFAULT_OPTS:+$FZF_DEFAULT_OPTS }--color=16"
    if fzf_init=$(fzf --bash 2>/dev/null); then
        eval "$fzf_init"
    elif [ -f /usr/share/doc/fzf/examples/key-bindings.bash ]; then
        source /usr/share/doc/fzf/examples/key-bindings.bash
    fi
fi

# ── Yazi shell wrapper (changes cwd when exiting with q) ─────
if command -v yazi &>/dev/null; then
    ly() {
        local tmp cwd
        tmp="$(mktemp -t "yazi-cwd.XXXXXX")"
        yazi "$@" --cwd-file="$tmp"
        IFS= read -r -d '' cwd < "$tmp"
        # Unwrap Yazi virtual search URLs (e.g. search://whatchanged 1//path -> /path)
        if [[ "$cwd" == search://*//* ]]; then
            cwd="${cwd#*//*/}"
        fi
        [ -n "$cwd" ] && [ "$cwd" != "$PWD" ] && [ -d "$cwd" ] && builtin cd -- "$cwd"
        rm -f -- "$tmp"
    }
fi

# ── Starship prompt ──────────────────────────────────────
if command -v starship &>/dev/null; then
    eval "$(starship init bash)"
fi

# ── Live OSC 4/10/11/12 + dircolors sync across all open terminals ───────
_DOTFILES_OSC_MTIME=""
_dotfiles_sync_theme() {
    local osc="$HOME/.config/osc-palette.sh"
    [[ -f "$osc" ]] || return 0
    local mtime
    mtime=$(stat -c %Y "$osc" 2>/dev/null || stat -f %m "$osc" 2>/dev/null || true)
    if [[ -n "$mtime" && "$mtime" != "$_DOTFILES_OSC_MTIME" ]]; then
        _DOTFILES_OSC_MTIME="$mtime"
        source "$osc"
        [[ -f "$HOME/.dircolors" ]] && eval "$(dircolors "$HOME/.dircolors")"
    fi
}
_dotfiles_sync_theme
PROMPT_COMMAND="${PROMPT_COMMAND:+$PROMPT_COMMAND; }_dotfiles_sync_theme"

# ── Windows Terminal: disable BCE to prevent background streak on scroll ─
# WT_SESSION is set by Windows Terminal in all shells (including WSL).
# \e[?117h disables Background Color Erase (DECECM off) so that new lines
# created during scroll use the default background, not the prompt's last
# active segment color. See: https://github.com/microsoft/terminal/discussions/19747
if [[ -n "$WT_SESSION" ]]; then
    PROMPT_COMMAND="printf '\e[?117h'; ${PROMPT_COMMAND:-}"
    PS0=$'\033[?117l'
fi

# ── Prompt background streak fix (overflow + scroll) ─────────────────────
# Injects \e[49m\e[K] BEFORE each \n in PS1: resets background to default
# then erases to EOL, preventing powerline bg-color from bleeding to the
# right edge on scroll (BCE effect in most terminals).
# Nothing is injected AFTER \n so the last prompt line starts clean —
# the previous approach injected \e[2K] there which caused readline to
# misplace the cursor, eating the first ~5 typed characters.
# \001..\002 wrap non-printing chars so bash doesn't miscalculate prompt width.
# Runs after Starship sets PS1 via PROMPT_COMMAND, so appended not prepended.
_fix_prompt_streak() {
    local rs=$'\001' re=$'\002' nl=$'\n' esc=$'\e'
    PS1="${PS1//$nl/${rs}${esc}[49m${esc}[K${re}${nl}}"
}
PROMPT_COMMAND="${PROMPT_COMMAND:+$PROMPT_COMMAND; }_fix_prompt_streak"

# ── Cursor style: blinking beam for user, blinking underline for root ────
if [[ "${EUID:-$(id -u)}" -eq 0 ]]; then
    printf '\e[3 q'   # blinking underline for root
else
    printf '\e[5 q'   # blinking beam for user
fi
