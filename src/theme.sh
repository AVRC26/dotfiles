# Gogh 16-color ANSI theme CLI (lazy-loaded by ~/.bashrc on set-theme / get-theme).
# Deployed to ~/.config/dotfiles-theme.sh by init-dotfiles.sh.

_DOTFILES_GOGH_URL="https://raw.githubusercontent.com/Gogh-Co/Gogh/master/data/themes.json"

_dot_info() {
    if [[ -t 1 ]]; then printf '\033[0;36mINFO:\033[0m %s\n' "$*"; else printf 'INFO: %s\n' "$*"; fi
}
_dot_warn() {
    if [[ -t 2 ]]; then printf '\033[0;33mWARN:\033[0m %s\n' "$*" >&2; else printf 'WARN: %s\n' "$*" >&2; fi
}
_dot_err() {
    if [[ -t 2 ]]; then printf '\033[0;31mERROR:\033[0m %s\n' "$*" >&2; else printf 'ERROR: %s\n' "$*" >&2; fi
}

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
        _dot_err "set-theme: failed to fetch Gogh themes from $_DOTFILES_GOGH_URL"
        return 1
    fi
    if [[ ! -s "$tmp" ]]; then
        rm -f "$tmp"
        _dot_err "set-theme: parsed 0 themes from Gogh themes.json"
        return 1
    fi
    mv -f "$tmp" "$tsv"
    local count
    count=$(wc -l < "$tsv")
    _dot_info "Updated Gogh catalog ($count themes) → $tsv"
}

_dotfiles_apply_starship_template() {
    local tmpl="$1"
    local src_tmpl="$HOME/.config/starship/${tmpl}.toml"
    local out_toml="$HOME/.config/starship.toml"
    local yazi_toml="$HOME/.config/yazi/starship.toml"
    local sep=$''   # U+E0B0 powerline right-arrow

    if [[ ! -f "$src_tmpl" ]]; then
        _dot_err "set-theme: unknown starship template '$tmpl' (not found: $src_tmpl)"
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

    _dotfiles_sync_starship_variant "${DOTFILES_THEME_VARIANT:-dark}"
}

_dotfiles_sync_starship_variant() {
    local var="${1:-dark}" f
    for f in "$HOME/.config/starship.toml" "$HOME/.config/yazi/starship.toml"; do
        if [[ -f "$f" ]] && grep -q '^\[palettes\.light\]' "$f"; then
            sed -i "s|^palette[[:space:]]*=.*|palette     = '${var}'|" "$f"
        fi
    done
}

_dotfiles_preview_theme() {
    local helper="$HOME/.config/dotfiles-preview-theme.sh"
    [[ -f "$helper" ]] || helper="${DOTFILES_DIR:-}/src/preview-theme.sh"
    if [[ ! -f "$helper" ]]; then
        _dot_err "set-theme: preview helper not found ($helper)"
        return 1
    fi
    bash "$helper" "$@"
}

_dotfiles_analyze_theme_row() {
    awk -F'|' '
        function hex2dec(s,    i, c, n) {
            s = tolower(s); n = 0
            for (i = 1; i <= length(s); i++) {
                c = index("0123456789abcdef", substr(s, i, 1)) - 1
                n = n * 16 + (c < 0 ? 0 : c)
            }
            return n
        }
        function lum(h) {
            return (299 * hex2dec(substr(h, 2, 2)) + 587 * hex2dec(substr(h, 4, 2)) + 114 * hex2dec(substr(h, 6, 2))) / 1000
        }
        function adiff(a, b) { return a > b ? a - b : b - a }
        {
            for (i = 1; i <= NF; i++) c[i] = $i
            bg = lum(c[3]); fg = lum(c[4])
            fixes = ""

            # 1. Slot 8 (comments/docstrings) blends into bg -> copy from readable slot 7 or fg
            if (adiff(lum(c[14]), bg) < 25) {
                if (adiff(lum(c[13]), bg) >= 25) {
                    c[14] = c[13]; fixes = fixes "8<-7, "
                } else if (adiff(fg, bg) >= 25) {
                    c[14] = c[4]; fixes = fixes "8<-fg, "
                }
            }

            # 2. Normal (1-6) <-> Bright (9-14) fallback copies when one blends into bg
            for (k = 1; k <= 6; k++) {
                ni = k + 6; bi = k + 14
                nl = lum(c[ni]); bl = lum(c[bi])
                if (adiff(nl, bg) < 35 && adiff(bl, bg) >= 35) {
                    c[ni] = c[bi]; fixes = fixes k "<-" (k + 8) ", "
                } else if (adiff(bl, bg) < 35 && adiff(nl, bg) >= 35) {
                    c[bi] = c[ni]; fixes = fixes (k + 8) "<-" k ", "
                }
            }

            sub(/, $/, "", fixes)
            out = c[1]
            for (i = 2; i <= NF; i++) out = out "|" c[i]
            print out
            print fixes
        }
    ' <<< "$1"
}

_dotfiles_apply_vscode_theme() {
    local row="$1"
    local tmpl="$HOME/.config/vscode/theme-template.json"
    [[ -f "$tmpl" ]] || tmpl="${DOTFILES_DIR:-}/src/.config/vscode/theme-template.json"
    if [[ ! -f "$tmpl" ]]; then
        _dot_err "set-theme: VS Code template not found ($tmpl)"
        return 1
    fi

    local settings="${DOTFILES_VSCODE_SETTINGS:-}"
    if [[ -z "$settings" ]]; then
        if [[ -f "$HOME/.config/Code/User/settings.json" ]]; then
            settings="$HOME/.config/Code/User/settings.json"
        else
            local _wsl_cand
            for _wsl_cand in /mnt/c/Users/*/AppData/Roaming/Code/User/settings.json; do
                if [[ -f "$_wsl_cand" ]]; then settings="$_wsl_cand"; break; fi
            done
        fi
    fi
    if [[ -z "$settings" ]]; then
        _dot_err "set-theme: VS Code settings.json not found (set DOTFILES_VSCODE_SETTINGS or run Set-Theme -VSCode on Windows)"
        return 1
    fi

    local IFS='|'
    local -a cols
    read -r -a cols <<< "$row"
    local name="${cols[0]}" t_var="${cols[1]}" bg="${cols[2]}" fg="${cols[3]}" cur="${cols[4]}"
    local base_theme="Default Dark Modern" border="${cols[13]}" sel_bg="${cols[13]}" hover_bg="${cols[13]}"
    if [[ "$t_var" == "light" ]]; then
        base_theme="Default Light Modern"
        border="${cols[12]}"
        sel_bg="${cols[12]}"
        hover_bg="${cols[20]}"
    fi

    local rendered
    rendered=$(sed \
        -e "s|{{BASE_THEME}}|${base_theme}|g" \
        -e "s|{{BG}}|${bg}|g" \
        -e "s|{{FG}}|${fg}|g" \
        -e "s|{{CURSOR}}|${cur}|g" \
        -e "s|{{BORDER}}|${border}|g" \
        -e "s|{{SEL_BG}}|${sel_bg}|g" \
        -e "s|{{HOVER_BG}}|${hover_bg}|g" \
        -e "s|{{C0}}|${cols[5]}|g"   -e "s|{{C1}}|${cols[6]}|g" \
        -e "s|{{C2}}|${cols[7]}|g"   -e "s|{{C3}}|${cols[8]}|g" \
        -e "s|{{C4}}|${cols[9]}|g"   -e "s|{{C5}}|${cols[10]}|g" \
        -e "s|{{C6}}|${cols[11]}|g"  -e "s|{{C7}}|${cols[12]}|g" \
        -e "s|{{C8}}|${cols[13]}|g"  -e "s|{{C9}}|${cols[14]}|g" \
        -e "s|{{C10}}|${cols[15]}|g" -e "s|{{C11}}|${cols[16]}|g" \
        -e "s|{{C12}}|${cols[17]}|g" -e "s|{{C13}}|${cols[18]}|g" \
        -e "s|{{C14}}|${cols[19]}|g" -e "s|{{C15}}|${cols[20]}|g" \
        "$tmpl")

    local tmp_out tmp_clean
    tmp_out=$(mktemp "${settings}.XXXXXX") || return 1
    tmp_clean=$(mktemp "${settings}.clean.XXXXXX") || { rm -f "$tmp_out"; return 1; }
    mkdir -p "$(dirname "$settings")"

    # Strip JSONC comments (// and /* */) and trailing commas while preserving strings (e.g. "https://...")
    if [[ -s "$settings" ]]; then
        awk '
            {
                s = $0; n = length(s); out = ""
                for (i = 1; i <= n; i++) {
                    c = substr(s, i, 1); nx = (i < n ? substr(s, i + 1, 1) : "")
                    if (in_blk) {
                        if (c == "*" && nx == "/") { in_blk = 0; i++ }
                        continue
                    }
                    if (in_str) {
                        out = out c
                        if (c == "\\" && i < n) { out = out nx; i++ }
                        else if (c == "\"") { in_str = 0 }
                        continue
                    }
                    if (c == "\"") { in_str = 1; out = out c; continue }
                    if (c == "/" && nx == "/") { break }
                    if (c == "/" && nx == "*") { in_blk = 1; i++; continue }
                    out = out c
                }
                buf = buf out "\n"
            }
            END {
                # Remove trailing commas before } or ]
                while (match(buf, /,[ \t\r\n]*[\}\]]/)) {
                    buf = substr(buf, 1, RSTART - 1) substr(buf, RSTART + 1)
                }
                printf "%s", buf
            }
        ' "$settings" > "$tmp_clean"
    fi

    if command -v jq &>/dev/null; then
        if [[ -s "$tmp_clean" ]]; then
            if ! jq -s '.[0] * .[1]' "$tmp_clean" <(printf '%s\n' "$rendered") > "$tmp_out"; then
                rm -f "$tmp_out" "$tmp_clean"
                _dot_err "set-theme: failed to merge VS Code settings.json via jq"
                return 1
            fi
        else
            printf '%s\n' "$rendered" > "$tmp_out"
        fi
    elif command -v node &>/dev/null; then
        if ! node -e '
            const fs = require("fs");
            const raw = fs.existsSync(process.argv[1]) ? fs.readFileSync(process.argv[1], "utf8").trim() : "";
            const cur = raw ? JSON.parse(raw) : {};
            const patch = JSON.parse(process.argv[2]);
            Object.assign(cur, patch);
            fs.writeFileSync(process.argv[3], JSON.stringify(cur, null, 2) + "\n");
        ' "$tmp_clean" "$rendered" "$tmp_out"; then
            rm -f "$tmp_out" "$tmp_clean"
            _dot_err "set-theme: failed to merge VS Code settings.json via node"
            return 1
        fi
    else
        rm -f "$tmp_out" "$tmp_clean"
        _dot_err "set-theme: jq or node is required to merge VS Code settings.json"
        return 1
    fi
    rm -f "$tmp_clean"
    mv -f "$tmp_out" "$settings"
    _dot_info "Updated VS Code theme: $name ($t_var) → $settings"
}

set-theme() {
    local theme='' template='' variant='' search=''
    local do_list=0 do_random=0 do_update=0 do_preview=0 do_all_templates=0 do_fix=0 do_vscode=0 do_help=0
    local tsv="$HOME/.config/gogh-themes.tsv"

    while [[ $# -gt 0 ]]; do
        case "$1" in
            --theme|-t)             theme="$2";    shift 2 ;;
            --starship-template|-T)
                if [[ $# -ge 2 && "$2" != -* ]]; then
                    template="$2"; shift 2
                else
                    do_all_templates=1; shift
                fi
                ;;
            --variant|-v)           variant="$2";  shift 2 ;;
            --search|-s)            search="$2";   shift 2 ;;
            --list|-l)              do_list=1;     shift ;;
            --random|-r)            do_random=1;   shift ;;
            --update|-u)            do_update=1;   shift ;;
            --preview|-p)           do_preview=1;  shift ;;
            --fix|-x)               do_fix=1;      shift ;;
            --vscode|-vs)           do_vscode=1;   shift ;;
            --help|-h)              do_help=1;     shift ;;
            --*)  _dot_err "set-theme: unknown option '$1'"; return 1 ;;
            *)  [[ -z "$theme" ]] && { theme="$1"; shift; continue; }
                _dot_err "set-theme: unexpected argument '$1'"; return 1 ;;
        esac
    done

    if (( do_help )) || { [[ -z "$theme" && -z "$template" && -z "$search" ]] && (( !do_list && !do_random && !do_update && !do_preview && !do_all_templates && !do_vscode )); }; then
        cat <<'EOF'
Usage: set-theme [OPTIONS]
  --theme, -t NAME             Apply Gogh theme by name (case/slug-insensitive)
  --starship-template, -T [NAME] Switch Starship layout (dracula|moir|nerd-font|pills|powerline|sanmue|seeker|sepan); omit NAME with -p to preview all 8
  --preview, -p                Preview active theme, or temporarily preview -t/-r/-T without saving (+ optional ly/lg)
  --fix, -x                    Apply suggested within-theme ANSI slot copies for broken Gogh themes (works with -p)
  --vscode, -vs                Sync active (or newly applied) Gogh theme into VS Code settings.json
  --list, -l                   List Gogh themes with 16-color swatch strips
  --search, -s QUERY           Filter Gogh themes by substring
  --random, -r                 Apply a random Gogh theme
  --variant, -v dark|light     Filter --list / --search / --random by variant
  --update, -u                 Refresh ~/.config/gogh-themes.tsv from upstream Gogh
EOF
        local _classic_groups="Ayu:Ayu Dark|Ayu Mirage|Ayu Light;Catppuccin:Catppuccin Mocha|Catppuccin Macchiato|Catppuccin Frappe|Catppuccin Latte;Flexoki:Flexoki Dark|Flexoki Light;Gruvbox:Gruvbox Dark|Gruvbox Light;Kanagawa:Kanagawa Wave|Kanagawa Dragon|Kanagawa Lotus;Monokai Pro:Monokai Pro|Monokai Pro Machine|Monokai Pro Octagon|Monokai Pro Ristretto|Monokai Pro Spectrum|Monokai Pro Light;One Dark:One Dark|One Dark Pro|One Light;Tokyo Night:Tokyo Night Dark|Tokyo Night Terminal Storm|Tokyo Night Light"
        printf '\nClassic themes (exact Gogh names — top: ANSI 0-7, bottom: ANSI 8-15 + cursor):\n'
        if [[ -f "$tsv" ]]; then
            awk -F'|' -v groups="$_classic_groups" '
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
                { rows[$1] = $0 }
                END {
                    ng = split(groups, grp, ";")
                    for (g = 1; g <= ng; g++) {
                        split(grp[g], kv, ":")
                        printf "  %s:\n", kv[1]
                        nt = split(kv[2], names, "|")
                        for (k = 1; k <= nt; k++) {
                            if (names[k] in rows) {
                                split(rows[names[k]], cols, "|")
                                printf "    \033[48;2;%sm \033[38;2;%sm%-28s\033[0m \033[2m%-5s\033[0m ", hexrgb(cols[3]), hexrgb(cols[4]), cols[1], cols[2]
                                for (i = 6; i <= 13; i++) printf "\033[38;2;%sm██\033[0m", hexrgb(cols[i])
                                printf "\n    \033[48;2;%sm \033[38;2;%sm█ \033[38;2;%sm%-26s\033[0m       ", hexrgb(cols[3]), hexrgb(cols[5]), hexrgb(cols[4]), "cursor"
                                for (i = 14; i <= 21; i++) printf "\033[38;2;%sm██\033[0m", hexrgb(cols[i])
                                printf "\n"
                            } else {
                                printf "    %s\n", names[k]
                            }
                        }
                    }
                }
            ' "$tsv"
        else
            awk -v groups="$_classic_groups" 'BEGIN {
                ng = split(groups, grp, ";")
                for (g = 1; g <= ng; g++) {
                    split(grp[g], kv, ":")
                    printf "  %s:\n", kv[1]
                    nt = split(kv[2], names, "|")
                    for (k = 1; k <= nt; k++) printf "    %s\n", names[k]
                }
            }'
        fi
        return 0
    fi

    if (( do_update )); then
        _dotfiles_gogh_update "$tsv" || return 1
        [[ -z "$theme" && -z "$template" && -z "$search" ]] && (( !do_list && !do_random && !do_preview )) && return 0
    fi

    if [[ -n "$template" ]]; then
        if (( do_preview )); then
            if [[ ! -f "$HOME/.config/starship/${template}.toml" ]]; then
                _dot_err "set-theme: unknown starship template '$template' (not found: $HOME/.config/starship/${template}.toml)"
                return 1
            fi
            if [[ -z "$theme" && -z "$search" ]] && (( !do_list && !do_random )); then
                DOTFILES_PREVIEW_TEMPLATE="$template" _dotfiles_preview_theme
                return $?
            fi
        else
            _dotfiles_apply_starship_template "$template" || return 1
            _dot_info "Starship template: $template"
            if [[ -z "$theme" && -z "$search" ]] && (( !do_list && !do_random )); then
                return 0
            fi
        fi
    fi

    if (( do_all_templates && !do_preview )); then
        _dot_err "set-theme: --starship-template requires a template name (or pass -p to preview all 8)"
        return 1
    fi

    if (( do_all_templates )) && [[ -z "$theme" && -z "$search" ]] && (( !do_list && !do_random )); then
        _dotfiles_preview_theme --starship-template
        return $?
    fi

    if (( do_preview )) && [[ -z "$theme" && -z "$search" ]] && (( !do_list && !do_random )); then
        _dotfiles_preview_theme
        return $?
    fi

    if (( do_vscode )) && [[ -z "$theme" && -z "$search" ]] && (( !do_list && !do_random && !do_preview )); then
        if [[ ! -f "$HOME/.config/dotfiles-theme" ]]; then
            _dot_err "set-theme: no active theme — pass -t NAME with --vscode"
            return 1
        fi
        IFS='|' read -r theme _ < "$HOME/.config/dotfiles-theme"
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
        _dot_err "set-theme: theme '$theme' not found — try: set-theme --search '$theme'"
        return 1
    fi

    local _fixed_row='' _fixes=''
    {
        IFS= read -r _fixed_row
        IFS= read -r _fixes
    } < <(_dotfiles_analyze_theme_row "$row")

    local IFS='|'
    local -a cols
    read -r -a cols <<< "$row"
    local name="${cols[0]}" t_var="${cols[1]}"

    if (( do_fix )); then
        if [[ -z "$_fixes" ]]; then
            _dot_err "set-theme: '$name' has no detected contrast issues — --fix not needed"
            return 1
        fi
        row="$_fixed_row"
        read -r -a cols <<< "$row"
    fi
    local bg="${cols[2]}" fg="${cols[3]}" cur="${cols[4]}"

    local osc="$HOME/.config/osc-palette.sh"
    if (( do_preview || do_all_templates )); then
        local _prev_rc=0
        if (( do_all_templates )); then
            DOTFILES_THEME_VARIANT="$t_var" DOTFILES_PREVIEW_NAME="$name" DOTFILES_PREVIEW_VARIANT="$t_var" DOTFILES_PREVIEW_ROW="$row" \
                _dotfiles_preview_theme --starship-template || _prev_rc=$?
        else
            DOTFILES_THEME_VARIANT="$t_var" DOTFILES_PREVIEW_NAME="$name" DOTFILES_PREVIEW_VARIANT="$t_var" DOTFILES_PREVIEW_ROW="$row" DOTFILES_PREVIEW_TEMPLATE="$template" \
                _dotfiles_preview_theme || _prev_rc=$?
        fi
        if (( do_fix )); then
            _dot_info "Previewed with slot fix ($name): $_fixes"
        elif [[ -n "$_fixes" ]]; then
            _dot_warn "'$name' has low-contrast ANSI slot(s) — suggested fix: $_fixes"
            _dot_info "Re-run with -x/--fix to preview or apply (e.g. set-theme -t \"$name\" -p -x)"
        fi
        if [[ -t 0 && -t 1 ]]; then
            local _ans=''
            read -r -n 1 -p "Apply theme '$name'? [y/N] " _ans
            [[ -n "$_ans" ]] && printf '\n'
            if [[ "$_ans" =~ ^[Yy]$ ]]; then
                if (( !do_fix )) && [[ -n "$_fixes" ]]; then
                    local _fix_ans=''
                    read -r -n 1 -p "Apply with --fix ($_fixes)? [Y/n] " _fix_ans
                    [[ -n "$_fix_ans" ]] && printf '\n'
                    if [[ -z "$_fix_ans" || "$_fix_ans" =~ ^[Yy]$ ]]; then
                        do_fix=1
                        row="$_fixed_row"
                        read -r -a cols <<< "$row"
                        bg="${cols[2]}"; fg="${cols[3]}"; cur="${cols[4]}"
                    fi
                fi
                if [[ -n "$template" ]]; then
                    _dotfiles_apply_starship_template "$template" || return 1
                    _dot_info "Starship template: $template"
                fi
            else
                local _again_ans=''
                read -r -n 1 -p "Preview another random theme? [Y/n] " _again_ans
                [[ -n "$_again_ans" ]] && printf '\n'
                if [[ -z "$_again_ans" || "$_again_ans" =~ ^[Yy]$ ]]; then
                    local -a _next_args=(--random --preview)
                    [[ -n "$variant" ]] && _next_args+=(--variant "$variant")
                    if [[ -n "$template" ]]; then
                        _next_args+=(--starship-template "$template")
                    elif (( do_all_templates )); then
                        _next_args+=(--starship-template)
                    fi
                    (( do_vscode )) && _next_args+=(--vscode)
                    set-theme "${_next_args[@]}"
                    return $?
                fi
                return $_prev_rc
            fi
        else
            return $_prev_rc
        fi
    fi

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
    _dotfiles_sync_starship_variant "$t_var"

    if declare -F _dotfiles_sync_theme &>/dev/null; then
        _DOTFILES_OSC_MTIME=""
        _dotfiles_sync_theme
    else
        source "$osc"
    fi
    if (( do_fix )); then
        _dot_info "Applied: $name ($t_var) [slot fix: $_fixes]"
    else
        _dot_info "Applied: $name ($t_var)"
        if [[ -n "$_fixes" ]]; then
            _dot_warn "'$name' has low-contrast ANSI slot(s) — suggested fix: $_fixes"
            _dot_info "Re-run with -x/--fix to apply (e.g. set-theme -t \"$name\" -x)"
        fi
    fi
    if (( do_vscode )); then
        _dotfiles_apply_vscode_theme "$row" || return 1
    fi
}

get-theme() {
    local theme_file="$HOME/.config/dotfiles-theme"
    local tmpl_file="$HOME/.config/dotfiles-starship-template"

    if [[ ! -f "$theme_file" ]]; then
        _dot_err "get-theme: no active theme — run set-theme first"
        return 1
    fi

    local name variant template
    IFS='|' read -r name variant < "$theme_file"
    template=$(cat "$tmpl_file" 2>/dev/null || echo "unknown")

    printf "Theme:    %s\nVariant:  %s\nTemplate: %s\n" \
        "$name" "${variant:-dark}" "$template"
}
