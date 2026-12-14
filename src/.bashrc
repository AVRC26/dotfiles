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
    alias ll='eza -la --icons=auto --git --git-repos --group-directories-first'
    alias la='eza -a --icons=auto --git --group-directories-first'
    alias lt='eza --tree --level=2 --icons=auto --git --group-directories-first'
else
    alias ll='ls -lart'
fi
alias vi='nvim'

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

# ── Theme switcher (Gogh 16-color ANSI via OSC 4/10/11/12 — pure Bash) ───
DOTFILES_DIR="/usr/local/share/dotfiles"
_DOTFILES_GOGH_URL="https://raw.githubusercontent.com/Gogh-Co/Gogh/master/data/themes.json"

_dotfiles_gogh_update() {
    local tsv="${1:-$HOME/.config/gogh-themes.tsv}"
    mkdir -p "$(dirname "$tsv")"
    local tmp
    tmp=$(mktemp "${tsv}.XXXXXX") || return 1
    if ! curl -fsSL "$_DOTFILES_GOGH_URL" | awk '
        function val(line,    s) {
            sub(/^[^:]*:[ \t]*"/, "", line)
            sub(/"[ \t]*,?[ \t]*$/, "", line)
            return line
        }
        /^[ \t]*\{/ { delete f; next }
        /"name":/       { f["name"] = val($0); next }
        /"variant":/    { f["variant"] = val($0); next }
        /"background":/ { f["bg"] = val($0); next }
        /"foreground":/ { f["fg"] = val($0); next }
        /"cursor":/     { f["cursor"] = val($0); next }
        /"color_[0-9][0-9]":/ {
            k = $0; sub(/^[^"]*"/, "", k); sub(/".*$/, "", k)
            f[k] = val($0); next
        }
        /^[ \t]*\}/ {
            if (f["name"] != "" && f["bg"] != "" && f["fg"] != "" && f["color_01"] != "") {
                v = (f["variant"] != "" ? f["variant"] : "dark")
                cur = (f["cursor"] != "" ? f["cursor"] : f["fg"])
                printf "%s|%s|%s|%s|%s", f["name"], v, f["bg"], f["fg"], cur
                for (i = 1; i <= 16; i++) {
                    printf "|%s", f[sprintf("color_%02d", i)]
                }
                printf "\n"
            }
        }
    ' > "$tmp"; then
        rm -f "$tmp"
        echo "set-theme: failed to fetch Gogh themes from $_DOTFILES_GOGH_URL" >&2
        return 1
    fi
    if [[ ! -s "$tmp" ]]; then
        rm -f "$tmp"
        echo "set-theme: parsed 0 themes from Gogh themes.json" >&2
        return 1
    fi
    mv -f "$tmp" "$tsv"
    local count
    count=$(wc -l < "$tsv")
    echo "INFO: Updated Gogh catalog ($count themes) → $tsv"
}

_dotfiles_apply_starship_template() {
    local tmpl="$1"
    local src_tmpl="$HOME/.config/starship/${tmpl}.toml"
    local out_toml="$HOME/.config/starship.toml"
    local yazi_toml="$HOME/.config/yazi/starship.toml"
    local sep=$''   # U+E0B0 powerline right-arrow

    if [[ ! -f "$src_tmpl" ]]; then
        echo "set-theme: unknown starship template '$tmpl' (not found: $src_tmpl)" >&2
        return 1
    fi
    mkdir -p "$HOME/.config" "$HOME/.config/yazi"
    sed "s/{{SEP_TRANS}}/${sep}/g" "$src_tmpl" > "$out_toml"
    echo "$tmpl" > "$HOME/.config/dotfiles-starship-template"

    # Derive 1-line Yazi starship header (Row 2 only, $fill -> " ", add_newline = false)
    awk '
        /^format[ \t]*=[ \t]*"""/ { in_fmt = 1; saw_lb = 0; print; next }
        in_fmt {
            if ($0 ~ /"""/) {
                in_fmt = 0
                print
                next
            }
            if ($0 ~ /\$line_break/) {
                if (!saw_lb) { saw_lb = 1; next }
                # Second $line_break starts $character row — stop emitting rows
                saw_lb = 2; next
            }
            if (saw_lb == 1) {
                gsub(/\$fill/, " ")
                print
            }
            next
        }
        /^add_newline[ \t]*=/ { print "add_newline = false"; next }
        { print }
    ' "$out_toml" > "$yazi_toml"
}

set-theme() {
    local theme='' template='' variant='' search=''
    local do_list=0 do_random=0 do_update=0 do_help=0
    local tsv="$HOME/.config/gogh-themes.tsv"

    while [[ $# -gt 0 ]]; do
        case "$1" in
            --theme|-t)             theme="$2";    shift 2 ;;
            --starship-template|-T) template="$2"; shift 2 ;;
            --variant|-v)           variant="$2";  shift 2 ;;
            --search|-s)            search="$2";   shift 2 ;;
            --list|-l)              do_list=1;     shift ;;
            --random|-r)            do_random=1;   shift ;;
            --update|-u)            do_update=1;   shift ;;
            --help|-h)              do_help=1;     shift ;;
            --*)  echo "set-theme: unknown option '$1'" >&2; return 1 ;;
            *)  [[ -z "$theme" ]] && { theme="$1"; shift; continue; }
                echo "set-theme: unexpected argument '$1'" >&2; return 1 ;;
        esac
    done

    if (( do_help )) || { [[ -z "$theme" && -z "$template" && -z "$search" ]] && (( !do_list && !do_random && !do_update )); }; then
        cat <<'EOF'
Usage: set-theme [OPTIONS]
  --theme, -t NAME             Apply Gogh theme by name (case/slug-insensitive)
  --starship-template, -T NAME Switch Starship layout (dracula|moir|nerd-font|pills|powerline|sanmue|seeker|sepan)
  --list, -l                   List Gogh themes with 16-color swatch strips
  --search, -s QUERY           Filter Gogh themes by substring
  --random, -r                 Apply a random Gogh theme
  --variant, -v dark|light     Filter --list / --search / --random by variant
  --update, -u                 Refresh ~/.config/gogh-themes.tsv from upstream Gogh
EOF
        return 0
    fi

    if (( do_update )); then
        _dotfiles_gogh_update "$tsv" || return 1
        [[ -z "$theme" && -z "$template" && -z "$search" ]] && (( !do_list && !do_random )) && return 0
    fi

    if [[ -n "$template" ]]; then
        _dotfiles_apply_starship_template "$template" || return 1
        echo "INFO: Starship template: $template"
        [[ -z "$theme" && -z "$search" ]] && (( !do_list && !do_random )) && return 0
    fi

    if [[ ! -f "$tsv" ]]; then
        _dotfiles_gogh_update "$tsv" || return 1
    fi

    if (( do_list )) || [[ -n "$search" ]]; then
        awk -F'|' -v q="$(printf '%s' "$search" | tr '[:upper:]' '[:lower:]')" -v v="$variant" '
            function hex2dec(s,    i, c, n) {
                s = tolower(s); n = 0
                for (i = 1; i <= length(s); i++) {
                    c = index("0123456789abcdef", substr(s, i, 1)) - 1
                    n = n * 16 + (c < 0 ? 0 : c)
                }
                return n
            }
            function hexrgb(h) {
                return hex2dec(substr(h, 2, 2)) ";" hex2dec(substr(h, 4, 2)) ";" hex2dec(substr(h, 6, 2))
            }
            {
                if (v != "" && $2 != v) next
                if (q != "" && index(tolower($1), q) == 0) next
                printf "\033[48;2;%sm \033[38;2;%sm%-32s\033[0m \033[2m%-5s\033[0m ", hexrgb($3), hexrgb($4), $1, $2
                for (i = 6; i <= 13; i++) printf "\033[38;2;%sm██\033[0m", hexrgb($i)
                printf "\n"
            }
        ' "$tsv"
        return 0
    fi

    local row=''
    if (( do_random )); then
        row=$(awk -F'|' -v v="$variant" 'v == "" || $2 == v { print }' "$tsv" | shuf -n 1)
    else
        local norm_q
        norm_q=$(printf '%s' "$theme" | tr '[:upper:]' '[:lower:]' | tr -cd 'a-z0-9')
        row=$(awk -F'|' -v q="$norm_q" '
            {
                n = tolower($1); gsub(/[^a-z0-9]/, "", n)
                if (n == q) { print; exit }
            }
        ' "$tsv")
    fi

    if [[ -z "$row" ]]; then
        echo "set-theme: theme '$theme' not found — try: set-theme --search '$theme'" >&2
        return 1
    fi

    local IFS='|'
    local -a cols
    read -r -a cols <<< "$row"
    local name="${cols[0]}" t_var="${cols[1]}" bg="${cols[2]}" fg="${cols[3]}" cur="${cols[4]}"

    local osc="$HOME/.config/osc-palette.sh"
    mkdir -p "$HOME/.config"
    {
        printf '# Generated by set-theme (Gogh: %s [%s]) — do not edit directly.\n' "$name" "$t_var"
        printf 'export DOTFILES_THEME_VARIANT="%s"\n' "$t_var"
        printf '[ -t 1 ] || return 0 2>/dev/null || exit 0\n'
        printf '[ "${TERM:-dumb}" = "dumb" ] && { return 0 2>/dev/null || exit 0; }\n'
        printf '_dot_osc() {\n'
        printf '    if [ -n "${TMUX:-}" ]; then\n'
        printf '        printf '\''\\033Ptmux;\\033\\033]%%s\\007\\033\\\\'\'' "$1"\n'
        printf '    else\n'
        printf '        printf '\''\\033]%%s\\007'\'' "$1"\n'
        printf '    fi\n'
        printf '}\n'
        printf '_dot_osc "10;%s"\n' "$fg"
        printf '_dot_osc "11;%s"\n' "$bg"
        printf '_dot_osc "12;%s"\n' "$cur"
        local idx
        for idx in {0..15}; do
            printf '_dot_osc "4;%d;%s"\n' "$idx" "${cols[$((idx + 5))]}"
        done
        printf 'unset -f _dot_osc\n'
    } > "$osc"

    printf '%s|%s\n' "$name" "$t_var" > "$HOME/.config/dotfiles-theme"

    if declare -F _dotfiles_sync_theme &>/dev/null; then
        _DOTFILES_OSC_MTIME=""
        _dotfiles_sync_theme
    else
        source "$osc"
    fi
    echo "INFO: Applied: $name ($t_var)"
}

get-theme() {
    local theme_file="$HOME/.config/dotfiles-theme"
    local tmpl_file="$HOME/.config/dotfiles-starship-template"

    if [[ ! -f "$theme_file" ]]; then
        echo "get-theme: no active theme — run set-theme first" >&2
        return 1
    fi

    local name variant template
    IFS='|' read -r name variant < "$theme_file"
    template=$(cat "$tmpl_file" 2>/dev/null || echo "unknown")

    printf "Theme:    %s\nVariant:  %s\nTemplate: %s\n" \
        "$name" "${variant:-dark}" "$template"
}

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
