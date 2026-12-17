#!/usr/bin/env bash
# Pure-Bash test suite for zero-Python Gogh + 16-color ANSI dotfiles configs and set-theme.
# Usage: bash src/tests/test_gogh_theme.sh

set -uo pipefail

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
SRC_DIR="$REPO_ROOT/src"
BASHRC="$SRC_DIR/.bashrc"

PASS_COUNT=0
FAIL_COUNT=0

# Record a passing or failing assertion with a readable label.
assert_ok() {
    local label="$1"
    shift
    if "$@"; then
        printf '  PASS  %s\n' "$label"
        PASS_COUNT=$((PASS_COUNT + 1))
    else
        printf '  FAIL  %s\n' "$label" >&2
        FAIL_COUNT=$((FAIL_COUNT + 1))
    fi
}

assert_contains() {
    local label="$1" haystack="$2" needle="$3"
    if [[ "$haystack" == *"$needle"* ]]; then
        printf '  PASS  %s\n' "$label"
        PASS_COUNT=$((PASS_COUNT + 1))
    else
        printf '  FAIL  %s (missing: %s)\n' "$label" "$needle" >&2
        FAIL_COUNT=$((FAIL_COUNT + 1))
    fi
}

assert_not_contains() {
    local label="$1" haystack="$2" needle="$3"
    if [[ "$haystack" != *"$needle"* ]]; then
        printf '  PASS  %s\n' "$label"
        PASS_COUNT=$((PASS_COUNT + 1))
    else
        printf '  FAIL  %s (unexpected: %s)\n' "$label" "$needle" >&2
        FAIL_COUNT=$((FAIL_COUNT + 1))
    fi
}

# Create an isolated HOME with fixture Gogh catalog and Starship templates.
TMP_HOME="$(mktemp -d -t dotfiles-bash-test.XXXXXX)"
trap 'rm -rf -- "$TMP_HOME"' EXIT

mkdir -p "$TMP_HOME/.config/starship" "$TMP_HOME/.config/yazi" "$TMP_HOME/.config/vscode"
cat > "$TMP_HOME/.config/gogh-themes.tsv" <<'EOF'
Monokai Pro|dark|#2d2a2e|#fcfcfa|#fcfcfa|#2d2a2e|#ff6188|#a9dc76|#ffd866|#fc9867|#ab9df2|#78dce8|#fcfcfa|#727072|#ff6188|#a9dc76|#ffd866|#fc9867|#ab9df2|#78dce8|#fcfcfa
Catppuccin Mocha|dark|#1e1e2e|#cdd6f4|#f5e0dc|#45475a|#f38ba8|#a6e3a1|#f9e2af|#89b4fa|#f5c2e7|#94e2d5|#bac2de|#585b70|#f38ba8|#a6e3a1|#f9e2af|#89b4fa|#f5c2e7|#94e2d5|#a6adc8
Catppuccin Latte|light|#eff1f5|#4c4f69|#dc8a78|#5c5f77|#d20f39|#40a02b|#df8e1d|#1e66f5|#ea76cb|#179299|#acb0be|#6c6f85|#de293e|#49af3d|#eea02d|#456eff|#fe85d8|#2d9fa8|#bcc0cc
Gruvbox Light|light|#fbf1c7|#3c3836|#3c3836|#fbf1c7|#cc241d|#98971a|#d79921|#458588|#b16286|#689d6a|#7c6f64|#928374|#9d0006|#79740e|#b57614|#076678|#8f3f71|#427b58|#3c3836
Paris|dark|#1f142e|#faf5ff|#faf5ff|#1f142e|#f04f78|#4bd278|#ffe04a|#6df2ff|#c8a2ff|#6df2ff|#1f142e|#c8a2ff|#f04f78|#4bd278|#ffe04a|#6df2ff|#c8a2ff|#6df2ff|#faf5ff
Tokyo Night Light|light|#d5d6db|#343b58|#343b58|#0f0f14|#8c4351|#485e30|#8f5e15|#34548a|#5a4a78|#0f4b6e|#343b58|#9699a3|#8c4351|#485e30|#8f5e15|#34548a|#5a4a78|#0f4b6e|#343b58
Minimal Kiwi Theme|dark|#212121|#828989|#828989|#191919|#F44747|#C3E88D|#FFCB6B|#6796E6|#F07178|#89DDFF|#B2CCD6|#191919|#3D1212|#1A2536|#3D3019|#6796E6|#3D1D1F|#1F3538|#2B3236
EOF
cp "$SRC_DIR/.config/starship/"*.toml "$TMP_HOME/.config/starship/"
cp "$SRC_DIR/theme.sh" "$TMP_HOME/.config/dotfiles-theme.sh"
cp "$SRC_DIR/preview-theme.sh" "$TMP_HOME/.config/dotfiles-preview-theme.sh"
cp "$SRC_DIR/.config/vscode/theme-template.json" "$TMP_HOME/.config/vscode/theme-template.json"
chmod +x "$TMP_HOME/.config/dotfiles-preview-theme.sh"

# Run a command after sourcing src/.bashrc in interactive-bypass mode inside TMP_HOME.
run_in_bashrc() {
    local cmd="$1"
    HOME="$TMP_HOME" TERM="xterm-256color" bash -c "
        eval \"\$(sed '3,6d' '$BASHRC')\"
        $cmd
    "
}

printf '==> 1. Shell script syntax checks\n'
assert_ok "bash -n src/.bashrc" bash -n "$SRC_DIR/.bashrc"
assert_ok "bash -n src/theme.sh" bash -n "$SRC_DIR/theme.sh"
assert_ok "bash -n src/preview-theme.sh" bash -n "$SRC_DIR/preview-theme.sh"
assert_ok "bash -n src/init-dotfiles.sh" bash -n "$SRC_DIR/init-dotfiles.sh"
assert_ok "bash -n dotfiles-bootstrap.sh" bash -n "$REPO_ROOT/dotfiles-bootstrap.sh"

printf '\n==> 2. Static 16-color ANSI configs\n'
starship_count=$(find "$SRC_DIR/.config/starship" -maxdepth 1 -name '*.toml' | wc -l)
assert_ok "9 Starship templates present" test "$starship_count" -eq 9
assert_ok "nonerd.toml has zero Nerd Font PUA glyphs" bash -c '! python3 -c "import sys; s=open(\"src/.config/starship/nonerd.toml\").read(); sys.exit(0 if any((0xE000<=ord(c)<=0xF8FF) or (0xF0000<=ord(c)<=0xFFFFD) for c in s) else 1)"'
assert_ok "Starship templates have no COLOR_* placeholders" bash -c "! grep -q '{{COLOR_' '$SRC_DIR/.config/starship/'*.toml"
assert_ok "Starship templates define [palettes.*]" bash -c "for f in '$SRC_DIR/.config/starship/'*.toml; do grep -q '^\[palettes\.' \"\$f\" || exit 1; done"
if command -v starship &>/dev/null; then
    assert_ok "All 8 Starship templates parse cleanly in starship" bash -c "for f in '$SRC_DIR/.config/starship/'*.toml; do STARSHIP_CONFIG=\"\$f\" starship print-config >/dev/null 2>&1 || exit 1; done"
fi

assert_ok "yazi/theme.toml has no placeholders" bash -c "! grep -q '{{' '$SRC_DIR/.config/yazi/theme.toml'"
assert_ok "yazi/theme.toml has [filetype] section" grep -q '^\[filetype\]' "$SRC_DIR/.config/yazi/theme.toml"
assert_ok "lazygit/config.yml has no placeholders" bash -c "! grep -q '{{' '$SRC_DIR/.config/lazygit/config.yml'"
assert_ok "eza/theme.yml has no placeholders" bash -c "! grep -q '{{' '$SRC_DIR/.config/eza/theme.yml'"
assert_ok "bat/config uses --theme=bat-ansi" grep -q -- '--theme=bat-ansi' "$SRC_DIR/.config/bat/config"
assert_ok "bat-ansi.tmTheme defines ANSI default (#00000001) & comment (#08000000)" \
    bash -c "grep -q '#00000001' '$SRC_DIR/.config/bat/themes/bat-ansi.tmTheme' && grep -q '#08000000' '$SRC_DIR/.config/bat/themes/bat-ansi.tmTheme'"
assert_ok "git/theme.conf uses bat-ansi without placeholders" \
    bash -c "grep -q 'syntax-theme.*=.*bat-ansi' '$SRC_DIR/.config/git/theme.conf' && ! grep -q '{{' '$SRC_DIR/.config/git/theme.conf'"
assert_ok "dircolors has static ANSI DIR 0;34 without placeholders" \
    bash -c "grep -q 'DIR    0;34' '$SRC_DIR/.config/dircolors' && ! grep -q '{{' '$SRC_DIR/.config/dircolors'"
assert_ok "vscode/theme-template.json contains expected role placeholders" \
    bash -c "grep -q '{{BASE_THEME}}' '$SRC_DIR/.config/vscode/theme-template.json' && grep -q '{{C15}}' '$SRC_DIR/.config/vscode/theme-template.json'"

printf '\n==> 3. Lua syntax checks (nvim + yazi)\n'
if command -v nvim &>/dev/null; then
    for rel in nvim/init.lua nvim/colors/ansi.lua yazi/init.lua; do
        assert_ok "Lua syntax: $rel" nvim --headless --clean \
            -c "lua assert(loadfile('$SRC_DIR/.config/$rel'))" -c "qa!"
    done
else
    printf '  SKIP  nvim not installed\n'
fi

printf '\n==> 4. set-theme / get-theme end-to-end\n'
out=$(run_in_bashrc 'set-theme --theme "catppuccin-latte"' 2>&1)
assert_contains "apply by slug outputs Applied: Catppuccin Latte (light)" "$out" "Applied: Catppuccin Latte (light)"
osc_txt=$(<"$TMP_HOME/.config/osc-palette.sh")
assert_contains "osc-palette.sh exports DOTFILES_THEME_VARIANT=light" "$osc_txt" 'export DOTFILES_THEME_VARIANT="light"'
assert_contains "osc-palette.sh sets OSC 11 bg" "$osc_txt" '_dot_osc "11;#eff1f5"'
assert_contains "osc-palette.sh sets OSC 10 fg" "$osc_txt" '_dot_osc "10;#4c4f69"'
assert_contains "osc-palette.sh sets OSC 4;0" "$osc_txt" '_dot_osc "4;0;#5c5f77"'
assert_contains "osc-palette.sh sets OSC 4;15" "$osc_txt" '_dot_osc "4;15;#bcc0cc"'
meta_txt=$(<"$TMP_HOME/.config/dotfiles-theme")
assert_ok "dotfiles-theme records Catppuccin Latte|light" test "$meta_txt" = "Catppuccin Latte|light"

err_out=$(run_in_bashrc 'set-theme --theme "NoSuchTheme999"' 2>&1)
rc=$?
assert_ok "unknown theme exits non-zero" test "$rc" -ne 0
assert_contains "unknown theme reports not found" "$err_out" "not found"

search_out=$(run_in_bashrc 'set-theme --search catppuccin --variant light' 2>&1)
assert_contains "--search --variant light includes Catppuccin Latte" "$search_out" "Catppuccin Latte"
assert_not_contains "--search --variant light excludes Catppuccin Mocha" "$search_out" "Catppuccin Mocha"

rand_out=$(run_in_bashrc 'set-theme --random --variant dark' 2>&1)
assert_contains "--random --variant dark applies dark theme" "$rand_out" "(dark)"

tmpl_out=$(run_in_bashrc "set-theme --starship-template sanmue --theme 'Monokai Pro'" 2>&1)
assert_contains "--starship-template + --theme succeeds" "$tmpl_out" "Applied: Monokai Pro (dark)"
starship_txt=$(<"$TMP_HOME/.config/starship.toml")
assert_not_contains "starship.toml resolves {{SEP_TRANS}}" "$starship_txt" "{{SEP_TRANS}}"
yazi_starship=$(<"$TMP_HOME/.config/yazi/starship.toml")
assert_contains "yazi/starship.toml sets add_newline = false" "$yazi_starship" "add_newline = false"
assert_not_contains "yazi/starship.toml strips \$fill" "$yazi_starship" '$fill'

gt_out=$(run_in_bashrc 'get-theme' 2>&1)
assert_contains "get-theme prints active theme" "$gt_out" "Monokai Pro"
assert_contains "get-theme prints variant" "$gt_out" "dark"
assert_contains "get-theme prints template" "$gt_out" "sanmue"

printf '\n==> 5. set-theme --preview headless smoke test\n'
prev_out=$(run_in_bashrc 'set-theme --preview' </dev/null 2>&1)
prev_rc=$?
assert_ok "set-theme --preview exits 0 non-interactively" test "$prev_rc" -eq 0
assert_contains "--preview renders PALETTE section" "$prev_out" "PALETTE"
assert_contains "--preview renders all Starship templates when -T omitted" "$prev_out" "── sanmue ──"
assert_contains "--preview renders GIT DIFF section" "$prev_out" "GIT DIFF"
assert_contains "--preview includes staged TypeScript diff" "$prev_out" "theme.ts"
assert_not_contains "--preview skips interactive prompt when not a TTY" "$prev_out" "Open interactive TUI previews"

single_tmpl_prev=$(run_in_bashrc 'set-theme -T moir -p' </dev/null 2>&1)
assert_contains "-T NAME -p renders only the requested template" "$single_tmpl_prev" "── moir ──"
assert_not_contains "-T NAME -p omits other templates" "$single_tmpl_prev" "── sanmue ──"
after_tmpl=$(<"$TMP_HOME/.config/dotfiles-starship-template")
assert_ok "-T NAME -p does not overwrite saved active template" test "$after_tmpl" = "sanmue"

tmp_prev_out=$(run_in_bashrc 'set-theme --theme "Catppuccin Latte" --preview' </dev/null 2>&1)
assert_contains "-t NAME -p shows previewed theme name" "$tmp_prev_out" "Catppuccin Latte (light)"
after_meta=$(<"$TMP_HOME/.config/dotfiles-theme")
assert_ok "-t NAME -p does not overwrite saved active theme" test "$after_meta" = "Monokai Pro|dark"

t_err_out=$(run_in_bashrc 'set-theme -T' 2>&1)
t_err_rc=$?
assert_ok "set-theme -T without -p exits non-zero" test "$t_err_rc" -ne 0
assert_contains "set-theme -T without -p reports missing template name" "$t_err_out" "requires a template name"

tmpl_prev_out=$(run_in_bashrc 'set-theme -T -p' </dev/null 2>&1)
tmpl_prev_rc=$?
assert_ok "set-theme -T -p exits 0" test "$tmpl_prev_rc" -eq 0
assert_contains "-T -p previews sanmue template" "$tmpl_prev_out" "── sanmue ──"
assert_contains "-T -p previews nerd-font template" "$tmpl_prev_out" "── nerd-font ──"
assert_contains "-T -p previews powerline template" "$tmpl_prev_out" "── powerline ──"

# Verify sanmue flips palette to light when applying a light theme
run_in_bashrc 'set-theme --theme "Catppuccin Latte"' >/dev/null 2>&1
sanmue_light=$(<"$TMP_HOME/.config/starship.toml")
assert_contains "sanmue switches to light palette on light theme" "$sanmue_light" "palette     = 'light'"

printf '\n==> 6. Theme health warning & --fix (-x)\n'
kiwi_warn=$(run_in_bashrc 'set-theme -t "Minimal Kiwi Theme" -p' </dev/null 2>&1)
assert_contains "broken accent/comment theme emits WARN at end of preview" "$kiwi_warn" "WARN:"
assert_contains "Minimal Kiwi suggests 8<-7 and 9<-1 slot copies" "$kiwi_warn" "8<-7, 9<-1"

kiwi_fix=$(run_in_bashrc 'set-theme -t "Minimal Kiwi Theme" -x' 2>&1)
assert_contains "--fix applies slot copies for broken accent theme" "$kiwi_fix" "slot fix: 8<-7, 9<-1"
kiwi_osc=$(<"$TMP_HOME/.config/osc-palette.sh")
assert_contains "--fix writes slot 1 hex into OSC 4;9" "$kiwi_osc" '_dot_osc "4;9;#F44747"'

clean_fix=$(run_in_bashrc 'set-theme -t "Catppuccin Mocha" -x' 2>&1)
clean_fix_rc=$?
assert_ok "--fix on clean theme exits non-zero" test "$clean_fix_rc" -ne 0
assert_contains "--fix on clean theme reports not needed" "$clean_fix" "not needed"

tnl_fix=$(run_in_bashrc 'set-theme -t "Tokyo Night Light" -x' 2>&1)
tnl_fix_rc=$?
assert_ok "Tokyo Night Light works natively without --fix (exits non-zero)" test "$tnl_fix_rc" -ne 0

paris_fix=$(run_in_bashrc 'set-theme -t "Paris" -x' 2>&1)
paris_fix_rc=$?
assert_ok "Paris works natively without --fix (exits non-zero)" test "$paris_fix_rc" -ne 0

printf '\n==> 7. VS Code --vscode (-V) sync\n'
if command -v jq &>/dev/null || command -v node &>/dev/null; then
    vs_file="$TMP_HOME/vscode-settings.json"
    cat > "$vs_file" <<'EOF'
{
  // JSONC line comment with trailing comma & URL string
  "editor.fontSize": 14,
  /* block comment */
  "homepage": "https://example.com/a//b",
}
EOF
    vs_out=$(DOTFILES_VSCODE_SETTINGS="$vs_file" run_in_bashrc 'set-theme -t "Catppuccin Latte" -V' 2>&1)
    vs_rc=$?
    assert_ok "set-theme -t NAME -V handles JSONC comments & trailing commas" test "$vs_rc" -eq 0
    assert_contains "-V reports VS Code update" "$vs_out" "Updated VS Code theme: Catppuccin Latte"
    vs_txt=$(<"$vs_file")
    assert_contains "-vs preserves existing VS Code settings" "$vs_txt" '"editor.fontSize": 14'
    assert_contains "-vs preserves URLs with // inside strings" "$vs_txt" 'https://example.com/a//b'
    assert_contains "-vs sets Default Light Modern for light theme" "$vs_txt" '"Default Light Modern"'
    assert_contains "-vs substitutes Catppuccin Latte bg" "$vs_txt" '#eff1f5'
    assert_not_contains "-vs leaves no {{ placeholders" "$vs_txt" '{{'
else
    printf '  SKIP  jq/node not installed for VS Code JSON merge test\n'
fi

printf '\n========================================\n'
printf 'Passed: %d  Failed: %d\n' "$PASS_COUNT" "$FAIL_COUNT"
(( FAIL_COUNT == 0 ))
