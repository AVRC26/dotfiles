#!/usr/bin/env bash
# Headless + optional interactive TUI theme preview for dotfiles (invoked by `set-theme --preview`).
# Exercises: 16-color ANSI palette, Starship, eza, bat, multi-hunk git diff (delta), Neovim Treesitter, and optional ly/lg.

set -uo pipefail

TEMPLATES_ONLY=0
for arg in "$@"; do
    [[ "$arg" == "--starship-template" ]] && TEMPLATES_ONLY=1
done
PREVIEW_COLS="${COLUMNS:-$(tput cols </dev/tty 2>/dev/null || echo 100)}"

tmp=$(mktemp -d -t dotfiles-preview.XXXXXX) || exit 1
_OSC_MODIFIED=0
_cleanup() {
    rm -rf -- "$tmp"
    if [[ -t 1 ]]; then
        printf '\033[0m\033[49m\033[K'
        if (( _OSC_MODIFIED )) && [[ -f "$HOME/.config/osc-palette.sh" ]]; then
            source "$HOME/.config/osc-palette.sh"
        fi
    fi
}
trap _cleanup EXIT
trap '[[ -t 1 ]] && printf "\n"; exit 130' INT
trap 'exit 143' TERM

# Seed a comprehensive git repo covering every eza filetype, git status, Python/TS tokens, and multi-hunk diffs
mkdir -p "$tmp/src" "$tmp/docs"
cat > "$tmp/README.md" <<'EOF'
# Theme Preview
EOF
cat > "$tmp/Makefile" <<'EOF'
all:
	@echo ok
EOF
printf '#!/usr/bin/env bash\necho ok\n' > "$tmp/run.sh"
chmod +x "$tmp/run.sh"
: > "$tmp/.env"
: > "$tmp/.env.example"
: > "$tmp/.gitignore"
: > "$tmp/.dockerignore"
: > "$tmp/.editorconfig"
: > "$tmp/Dockerfile"
: > "$tmp/CMakeLists.txt"
: > "$tmp/LICENSE"
: > "$tmp/config.ini"
: > "$tmp/compose.yaml"
: > "$tmp/ci.yml"
: > "$tmp/poetry.lock"
: > "$tmp/pyproject.toml"
: > "$tmp/app.properties"
: > "$tmp/nginx.conf"
: > "$tmp/main.tf"
: > "$tmp/package.json"
: > "$tmp/schema.sql"
: > "$tmp/data.csv"
: > "$tmp/notes.txt"
: > "$tmp/notes.bak"
: > "$tmp/server.pem"
: > "$tmp/report.pdf"
: > "$tmp/banner.png"
: > "$tmp/logo.svg"
: > "$tmp/track.mp3"
: > "$tmp/clip.mp4"
: > "$tmp/archive.tar.gz"
: > "$tmp/debug.log"
: > "$tmp/cache.pyc"
ln -sf README.md "$tmp/link.md"
ln -sf missing-target.txt "$tmp/broken.link"

cat > "$tmp/src/fib.py" <<'EOF'
def fibonacci(n: int) -> int:
    if n <= 1:
        return n
    return fibonacci(n - 1) + fibonacci(n - 2)


def main() -> None:
    for i in range(10):
        print(f"fib({i}) = {fibonacci(i)}")
EOF

cat > "$tmp/src/sample.py" <<'EOF'
"""Color theme manager."""
from __future__ import annotations

import json
import os
from typing import Optional

SUPPORTED = ["catppuccin", "gruvbox", "kanagawa", "monokai"]
VERSION = (2, 0, 0)


class ColorRole:
    """Maps semantic names to palette hex colors."""

    def __init__(self, name: str, hex_color: str, bold: bool = False) -> None:
        if not hex_color.startswith("#"):
            raise ValueError(f"Invalid hex: {hex_color!r}")
        self.name = name
        self.hex = hex_color
        self.bold = bold

    @property
    def rgb(self) -> tuple[int, int, int]:
        h = self.hex[1:]
        return int(h[0:2], 16), int(h[2:4], 16), int(h[4:6], 16)

    def is_dark(self) -> bool:
        r, g, b = self.rgb
        return (r * 299 + g * 587 + b * 114) // 1000 < 128


class Theme:
    """Manages a collection of color roles."""

    def __init__(self, name: str, flavor: str = "") -> None:
        self.name = name
        self.flavor = flavor
        self._roles: dict[str, ColorRole] = {}

    def add(self, role: str, color: str) -> None:
        self._roles[role] = ColorRole(role, color)

    def get(self, role: str) -> Optional[ColorRole]:
        return self._roles.get(role)

    @property
    def background(self) -> str:
        bg = self._roles.get("BG")
        return bg.hex if bg else "#1e1e2e"
EOF

cat > "$tmp/src/theme.ts" <<'EOF'
/** Theme metadata contract for staged TypeScript diff preview. */
export type Variant = "dark" | "light";

export interface ThemeSpec {
  readonly name: string;
  readonly variant: Variant;
  readonly slots: number;
}

export function formatTheme(spec: ThemeSpec): string {
  // Basic single-line formatter
  return `${spec.name} (${spec.variant})`;
}
EOF

if command -v git &>/dev/null; then
    git -C "$tmp" init -q -b main 2>/dev/null || git -C "$tmp" init -q
    git -C "$tmp" config user.name "preview"
    git -C "$tmp" config user.email "preview@local"
    git -C "$tmp" add .
    git -C "$tmp" commit -q -m "initial"
fi

# Staged changes: modify src/theme.ts + add docs/staged.md
cat > "$tmp/src/theme.ts" <<'EOF'
/** Theme metadata contract for staged TypeScript diff preview. */
export type Variant = "dark" | "light";

export interface ThemeSpec {
  readonly name: string;
  readonly variant: Variant;
  readonly slots: number;
  readonly template?: string;
}

export const DEFAULT_SLOTS = 16 as const;

export function formatTheme(spec: ThemeSpec, showSlots = true): string {
  // Exercise TS generics, nullish coalescing, template literals, and ternary
  const tpl = spec.template ?? "moir";
  const suffix = showSlots ? ` [${spec.slots}/${DEFAULT_SLOTS}]` : "";
  return `${spec.name} (${spec.variant}, ${tpl})${suffix}\n`;
}
EOF
printf 'staged note\n' > "$tmp/docs/staged.md"
printf 'untracked scratch\n' > "$tmp/untracked.txt"
if command -v git &>/dev/null; then
    git -C "$tmp" add src/theme.ts docs/staged.md
fi

# Unstaged changes: exact fibonacci diff from legacy preview-themes.py for apples-to-apples comparison,
# plus a few tiny unstaged edits in src/sample.py so `bat --style=numbers,changes` shows +, ~, _ gutter markers.
sed -i -e 's/VERSION = (2, 0, 0)/VERSION = (2, 1, 0)/' -e 's/^SUPPORTED =/# Active theme families\nSUPPORTED =/' "$tmp/src/sample.py"
cat > "$tmp/src/fib.py" <<'EOF'
from functools import lru_cache


@lru_cache(maxsize=None)
def fibonacci(n: int) -> int:
    if n < 0:
        raise ValueError(f"n must be non-negative, got {n}")
    if n <= 1:
        return n
    return fibonacci(n - 1) + fibonacci(n - 2)


def fibonacci_sequence(limit: int) -> list[int]:
    return [fibonacci(i) for i in range(limit)]


def main() -> None:
    seq = fibonacci_sequence(10)
    for i, val in enumerate(seq):
        print(f"fib({i:2d}) = {val}")
EOF

_hr=$'\033[90m────────────────────────────────────────────────────────────────\033[0m'
_cur_name="${DOTFILES_PREVIEW_NAME:-unknown}"
_cur_var="${DOTFILES_PREVIEW_VARIANT:-${DOTFILES_THEME_VARIANT:-dark}}"
_cur_tmpl="unknown"
if [[ "$_cur_name" == "unknown" && -f "$HOME/.config/dotfiles-theme" ]]; then
    IFS='|' read -r _cur_name _cur_var < "$HOME/.config/dotfiles-theme"
fi
[[ -f "$HOME/.config/dotfiles-starship-template" ]] && _cur_tmpl=$(<"$HOME/.config/dotfiles-starship-template")

# Pure-lookup ANSI (0-15 / default fg / default bg) -> exact Gogh RGB filter.
# Used for temporary previews (-t/-r -p) so scrollback keeps the previewed theme's exact colors without altering OSC.
_paint_preview_rgb() {
    local row="$1"
    awk -v row="$row" '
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
        function map_sgr(params,    a, n, i, code, out) {
            if (params == "") { n = 1; a[1] = "0" } else { n = split(params, a, ";") }
            out = ""
            for (i = 1; i <= n; i++) {
                code = a[i] + 0
                if (code == 0) {
                    out = (out == "" ? "" : out ";") "0;48;2;" bg ";38;2;" fg
                } else if (code >= 30 && code <= 37) {
                    out = (out == "" ? "" : out ";") "38;2;" pal[code - 30]
                } else if (code >= 90 && code <= 97) {
                    out = (out == "" ? "" : out ";") "38;2;" pal[code - 82]
                } else if (code == 39) {
                    out = (out == "" ? "" : out ";") "38;2;" fg
                } else if (code >= 40 && code <= 47) {
                    out = (out == "" ? "" : out ";") "48;2;" pal[code - 40]
                } else if (code >= 100 && code <= 107) {
                    out = (out == "" ? "" : out ";") "48;2;" pal[code - 92]
                } else if (code == 49) {
                    out = (out == "" ? "" : out ";") "48;2;" bg
                } else if ((code == 38 || code == 48) && i + 2 <= n && a[i + 1] == "5") {
                    idx = a[i + 2] + 0
                    if (idx >= 0 && idx <= 15) {
                        out = (out == "" ? "" : out ";") code ";2;" pal[idx]
                    } else {
                        out = (out == "" ? "" : out ";") code ";5;" idx
                    }
                    i += 2
                } else if ((code == 38 || code == 48) && i + 4 <= n && a[i + 1] == "2") {
                    out = (out == "" ? "" : out ";") code ";2;" a[i + 2] ";" a[i + 3] ";" a[i + 4]
                    i += 4
                } else {
                    out = (out == "" ? "" : out ";") a[i]
                }
            }
            return "\033[" out "m"
        }
        BEGIN {
            split(row, cols, "|")
            bg = hexrgb(cols[3])
            fg = hexrgb(cols[4])
            for (k = 0; k < 16; k++) pal[k] = hexrgb(cols[k + 6])
            esc = sprintf("\033")
        }
        {
            # Strip inline erase-to-EOL so we paint a clean full-width preview bg at EOL
            gsub(/\033\[K/, "")
            line = $0
            res = "\033[48;2;" bg "m\033[38;2;" fg "m"
            while (match(line, /\033\[[0-9;]*m/)) {
                res = res substr(line, 1, RSTART - 1)
                seq = substr(line, RSTART + 2, RLENGTH - 3)
                res = res map_sgr(seq)
                line = substr(line, RSTART + RLENGTH)
            }
            res = res line "\033[0;48;2;" bg "m\033[K\033[0m"
            print res
        }
    '
}

_emit_row_osc() {
    local row="$1"
    [ -t 1 ] || return 0
    local IFS='|'
    local -a cols
    read -r -a cols <<< "$row"
    _tmp_osc() {
        if [ -n "${TMUX:-}" ]; then
            printf '\033Ptmux;\033\033]%s\007\033\\' "$1"
        else
            printf '\033]%s\007' "$1"
        fi
    }
    _tmp_osc "10;${cols[3]}"
    _tmp_osc "11;${cols[2]}"
    _tmp_osc "12;${cols[4]}"
    local idx
    for idx in {0..15}; do
        _tmp_osc "4;$idx;${cols[$((idx + 5))]}"
    done
    unset -f _tmp_osc
}

_render_starship_templates() {
    local single="${1:-}"
    if ! command -v starship &>/dev/null; then
        if [[ -t 2 ]]; then printf '\033[0;31mERROR:\033[0m preview-theme: starship not installed\n' >&2; else printf 'ERROR: preview-theme: starship not installed\n' >&2; fi
        return 1
    fi
    local _nl=$'\n' _esc=$'\e' _sep=$''
    local _tmpl_dir="$HOME/.config/starship"
    local _tmp_cfg="$tmp/starship-preview.toml"
    local -a _list=(dracula moir nerd-font nonerd pills powerline sanmue seeker sepan)
    [[ -n "$single" ]] && _list=("$single")

    local _t _src _sp
    for _t in "${_list[@]}"; do
        _src="$_tmpl_dir/${_t}.toml"
        [[ -f "$_src" ]] || continue
        sed "s/{{SEP_TRANS}}/${_sep}/g" "$_src" > "$_tmp_cfg"
        if grep -q '^\[palettes\.light\]' "$_tmp_cfg"; then
            sed -i "s|^palette[[:space:]]*=.*|palette     = '${_cur_var}'|" "$_tmp_cfg"
        fi
        printf '\n\033[1;34m── %s ──\033[0m\n' "$_t"
        _sp=$(cd "$tmp" && STARSHIP_CONFIG="$_tmp_cfg" STARSHIP_SHELL=sh starship prompt --terminal-width="$PREVIEW_COLS" --status=1 --cmd-duration=12345 --jobs=2)
        printf '%s\033[49m\033[K\n' "${_sp//$_nl/${_esc}[49m${_esc}[K${_nl}}"
    done
}

_render_headless() {
if (( TEMPLATES_ONLY )); then
    printf '\n%s\n\033[1mSTARSHIP TEMPLATES\033[0m  %s (%s)\n%s\n' \
        "$_hr" "$_cur_name" "$_cur_var" "$_hr"
    _render_starship_templates "${DOTFILES_PREVIEW_TEMPLATE:-}"
    return $?
fi

printf '\n%s\n\033[1mPALETTE\033[0m  %s (%s)  |  starship: %s\n%s\n' \
    "$_hr" "$_cur_name" "$_cur_var" "$_cur_tmpl" "$_hr"
_pal_row="${DOTFILES_PREVIEW_ROW:-}"
if [[ -z "$_pal_row" && -f "$HOME/.config/gogh-themes.tsv" ]]; then
    _pal_row=$(awk -F'|' -v n="$_cur_name" '$1 == n { print; exit }' "$HOME/.config/gogh-themes.tsv")
fi
if [[ -n "$_pal_row" ]]; then
    awk -F'|' '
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
            printf "Base:          \033[48;2;%sm     \033[0m bg   \033[48;2;%sm     \033[0m fg   \033[48;2;%sm     \033[0m cursor\n", \
                hexrgb($3), hexrgb($4), hexrgb($5)
        }
    ' <<< "$_pal_row"
fi
printf 'Normal (0-7):  '
for i in {0..7}; do printf '\033[48;5;%dm  %d  \033[0m ' "$i" "$i"; done
printf '\nBright (8-15): '
for i in {8..15}; do printf '\033[48;5;%dm %2d  \033[0m ' "$i" "$i"; done
printf '\n'

if command -v eza &>/dev/null; then
    printf '\n%s\n\033[1mEZA\033[0m\n%s\n' "$_hr" "$_hr"
    (cd "$tmp" && eza -la --header --group-directories-first --icons --git --color=always)
    printf '\n'
    (cd "$tmp/src" && eza -la --header --icons --git --color=always)
fi

if command -v bat &>/dev/null; then
    printf '\n%s\n\033[1mBAT\033[0m\n%s\n' "$_hr" "$_hr"
    (cd "$tmp" && bat --color=always --paging=never --style=numbers,changes src/sample.py)
fi

if command -v starship &>/dev/null; then
    printf '\n%s\n\033[1mSTARSHIP\033[0m\n%s\n' "$_hr" "$_hr"
    _render_starship_templates "${DOTFILES_PREVIEW_TEMPLATE:-}"
fi

if command -v git &>/dev/null; then
    printf '\n%s\n\033[1mGIT DIFF (UNSTAGED PYTHON + STAGED TYPESCRIPT)\033[0m\n%s\n' "$_hr" "$_hr"
    _dcols="$PREVIEW_COLS"
    if command -v delta &>/dev/null; then
        git -C "$tmp" diff src/fib.py | delta --paging=never --width="$_dcols"
        git -C "$tmp" diff --staged src/theme.ts | delta --paging=never --width="$_dcols"
    else
        git -C "$tmp" -c color.ui=always diff src/fib.py
        git -C "$tmp" -c color.ui=always diff --staged src/theme.ts
    fi
fi

if command -v nvim &>/dev/null; then
    printf '\n%s\n\033[1mNEOVIM (TREESITTER + ANSI)\033[0m\n%s\n' "$_hr" "$_hr"
    nvim --headless "$tmp/src/sample.py" \
        -c 'lua
local buf = vim.api.nvim_get_current_buf()
vim.bo[buf].filetype = "python"
pcall(vim.treesitter.start, buf, "python")
pcall(function() vim.treesitter.get_parser(buf, "python"):parse() end)
local lines = vim.api.nvim_buf_get_lines(buf, 0, -1, false)
local function sgr(hl)
    local codes = { "0" }
    local ct = hl.cterm or {}
    if hl.bold or ct.bold then codes[#codes + 1] = "1" end
    if hl.italic or ct.italic then codes[#codes + 1] = "3" end
    if hl.underline or ct.underline then codes[#codes + 1] = "4" end
    if hl.reverse or ct.reverse then codes[#codes + 1] = "7" end
    if hl.ctermfg then
        local c = tonumber(hl.ctermfg)
        if c then codes[#codes + 1] = tostring(c < 8 and (30 + c) or (82 + c)) end
    end
    if hl.ctermbg then
        local c = tonumber(hl.ctermbg)
        if c then codes[#codes + 1] = tostring(c < 8 and (40 + c) or (92 + c)) end
    end
    return "\27[" .. table.concat(codes, ";") .. "m"
end
local function has_style(hl)
    local ct = hl.cterm or {}
    return hl.ctermfg ~= nil or hl.ctermbg ~= nil
        or hl.bold or hl.italic or hl.underline or hl.reverse
        or ct.bold or ct.italic or ct.underline or ct.reverse
end
local function resolve_hl(info)
    if info.treesitter and #info.treesitter > 0 then
        for i = #info.treesitter, 1, -1 do
            local cap = info.treesitter[i]
            for _, name in ipairs({ cap.hl_group, cap.hl_group_link }) do
                if name then
                    local hl = vim.api.nvim_get_hl(0, { name = name, link = false })
                    if has_style(hl) then return hl end
                end
            end
        end
    end
    if info.syntax and #info.syntax > 0 then
        for i = #info.syntax, 1, -1 do
            local cap = info.syntax[i]
            for _, name in ipairs({ cap.hl_group, cap.hl_group_link }) do
                if name then
                    local hl = vim.api.nvim_get_hl(0, { name = name, link = false })
                    if has_style(hl) then return hl end
                end
            end
        end
    end
    return nil
end
local out = {}
for lnum, line in ipairs(lines) do
    local row = { string.format("\27[90m%2d \27[0m", lnum) }
    local last = ""
    for col = 0, #line - 1 do
        local info = vim.inspect_pos(buf, lnum - 1, col)
        local hl = resolve_hl(info)
        local esc = hl and sgr(hl) or "\27[0m"
        if esc ~= last then row[#row + 1] = esc; last = esc end
        row[#row + 1] = line:sub(col + 1, col + 1)
    end
    row[#row + 1] = "\27[0m"
    out[#out + 1] = table.concat(row)
end
io.stdout:write(table.concat(out, "\n") .. "\n")
' -c 'qa!'
fi
}

if [[ -n "${DOTFILES_PREVIEW_ROW:-}" ]]; then
    _render_headless | _paint_preview_rgb "$DOTFILES_PREVIEW_ROW"
else
    _render_headless
fi

(( TEMPLATES_ONLY )) && exit 0

# Optional interactive TUI previews (only when attached to a real terminal)
if [[ -t 0 && -t 1 ]] && { command -v yazi &>/dev/null || command -v lazygit &>/dev/null; }; then
    printf '\n%s\n' "$_hr"
    ans=''
    read -r -n 1 -p "Open interactive TUI previews (ly, lg)? [Y/n] " ans
    [[ -n "$ans" ]] && printf '\n'
    if [[ -z "$ans" || "$ans" =~ ^[Yy]$ ]]; then
        if [[ -n "${DOTFILES_PREVIEW_ROW:-}" ]]; then
            _emit_row_osc "$DOTFILES_PREVIEW_ROW"
            _OSC_MODIFIED=1
        fi
        if command -v yazi &>/dev/null; then
            yazi "$tmp/src/sample.py"
        fi
        if command -v lazygit &>/dev/null; then
            lazygit -p "$tmp"
        fi
    fi
fi
