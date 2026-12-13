# Theme system — complete reference

Everything about how themes work, how to switch them, how to add new ones, and how the color data is managed.

---

## Contents

- [Quick usage — set-theme](#quick-usage--set-theme)
- [Starship prompt templates](#starship-prompt-templates)
- [How it works](#how-it-works)
- [File map](#file-map)
- [Color roles reference](#color-roles-reference)
- [Color selection philosophy](#color-selection-philosophy)
- [Managing palettes.json](#managing-palettesjson)
- [Adding a new theme — step by step](#adding-a-new-theme--step-by-step)
- [Testing a theme](#testing-a-theme)
- [preview-themes.py reference](#preview-themespy-reference)
- [get-colors.py reference](#get-colorspy-reference)

---

## Quick usage — set-theme

Switches Neovim, Starship, `ls` dircolors, `git`/`delta`, Lazygit, Yazi, `bat`, and `eza` colors in one command. Takes effect immediately in the current shell.

All arguments are **named**. The positional form still works for backwards compat but named is preferred.

### Linux / WSL (bash)

```bash
# Switch theme — named args
set-theme --theme monokai
set-theme --theme monokai --flavor spectrum
set-theme --theme catppuccin --flavor latte

# Switch prompt template (saved; persists across theme switches)
set-theme --theme monokai --starship-template nerd-font

# Theme + template in one call
set-theme --theme gruvbox --flavor dark --starship-template powerline

# List all available themes and flavors
set-theme --help

# Show active theme, flavor, and Starship template
get-theme

# Short aliases
set-theme -t monokai -f classic -T pills
```

Available themes and flavors:

```bash
set-theme --theme monokai                    # Monokai Pro — spectrum (user default)
set-theme --theme monokai --flavor classic
set-theme --theme monokai --flavor octagon
set-theme --theme monokai --flavor pro
set-theme --theme monokai --flavor machine
set-theme --theme monokai --flavor ristretto

set-theme --theme catppuccin                 # Catppuccin Mocha
set-theme --theme catppuccin --flavor latte  # light
set-theme --theme catppuccin --flavor frappe
set-theme --theme catppuccin --flavor macchiato

set-theme --theme gruvbox                    # Gruvbox light (root default: gruvbox/light + sanmue)
set-theme --theme gruvbox --flavor light     # root default
set-theme --theme gruvbox --flavor dark-hard
set-theme --theme gruvbox --flavor dark-soft
set-theme --theme gruvbox --flavor dark

set-theme --theme kanagawa                   # Kanagawa Wave
set-theme --theme kanagawa --flavor dragon
set-theme --theme kanagawa --flavor lotus    # light

set-theme --theme bearded                    # Bearded Arc (default)
set-theme --theme bearded --flavor oceanic
set-theme --theme bearded --flavor milkshake-raspberry
# 63 flavors total — see: python3 src/get-colors.py --show --theme bearded

set-theme --theme flexoki                    # Flexoki Dark
set-theme --theme flexoki --flavor light

set-theme --theme tokyonight                 # Tokyo Night
set-theme --theme tokyonight --flavor storm
set-theme --theme tokyonight --flavor moon
set-theme --theme tokyonight --flavor day    # nvim-only; terminal falls back to storm

set-theme --theme bamboo                     # Bamboo Vulgaris (default)
set-theme --theme bamboo --flavor multiplex  # greener variant
set-theme --theme bamboo --flavor light      # light theme

set-theme --theme oasis                      # Oasis Moonlight (default)
set-theme --theme oasis --flavor night
set-theme --theme oasis --flavor dune
set-theme --theme oasis --flavor lagoon
set-theme --theme oasis --flavor rose
set-theme --theme oasis --flavor twilight
set-theme --theme oasis --flavor luna
set-theme --theme oasis --flavor abyss
set-theme --theme oasis --flavor cactus
set-theme --theme oasis --flavor canyon
set-theme --theme oasis --flavor desert
set-theme --theme oasis --flavor midnight
set-theme --theme oasis --flavor mirage
set-theme --theme oasis --flavor scorpion
set-theme --theme oasis --flavor sol
set-theme --theme oasis --flavor starlight
# 16 flavors total — see: python3 src/get-colors.py --show --theme oasis

set-theme --theme onedarkpro                              # One Dark
set-theme --theme onedarkpro --flavor onelight            # light
set-theme --theme onedarkpro --flavor onedark_vivid       # more saturated variant
set-theme --theme onedarkpro --flavor onedark_dark        # pure-black background
```

Windows `Set-Theme` / `Get-Theme` usage → **[README.md — Windows setup](../README.md#windows-setup)**

**Install defaults:**

| Context | Theme | Flavor | Template |
|---------|-------|--------|----------|
| Linux / WSL — user | monokai | spectrum | moir |
| Linux / WSL — root | gruvbox | light | sanmue |
| Windows | catppuccin | macchiato | pills |

Defaults only apply on first install. Override with `--theme`, `--flavor`, `--starship-template` flags.

---

## Starship prompt templates

Eight prompt layouts are available. All use the same theme color palette — only the visual structure differs. The active template is saved in `~/.config/dotfiles-starship-template` and used by every future `set-theme` call.

All templates carry a stats line above the main prompt line: `$shell`/`$sudo`/`$shlvl`/`$env_var`
first, then RAM / normalized 1-min CPU load % (`load1 / nproc × 100%`) / disk `/` usage % / `$cmd_duration`, then
`$battery`/`$status`/`$jobs` last — network usage is deferred, not yet shown.

| Template | Description | Best for |
|----------|-------------|----------|
| `powerline` | Classic powerline segments, NF icons, left-only, stats line on top | Linux default |
| `pills` | Pill-shaped modules, box-draw borders, three-line (stats + prompt + cursor) | Windows Terminal |
| `nerd-font` | Dense NF v3 icons, fill-separated, stats line + prompt + cursor | NF power users |
| `dracula` | Badge-style pills on a `╭`/`│`/`╰─` frame with fill separator, three-line | Decorative |
| `seeker` | Three-line with `╭─`/`├─`/`╰─` borders and right bracket | Structured |
| `moir` | Dense powerline left + full right-side module list, stats line on top | Power users |
| `sanmue` | Three-line flat-bg, fill-split right-side modules, Power10k-inspired | NF v2 users |
| `sepan` | Powerline left-to-right segments, full module coverage, three-line | Power users |

> **Note — prompt background streak:** When prompts length is greater than the width of the terminal, the promp may show a colored streak to the right of the overflow line or the second line (`╰─❯`). Two root causes, both fixed automatically:
>
> | Environment | Cause | Fix |
> |---|---|---|
> | Windows Terminal (bash) | BCE: scroll paints new lines with last SGR bg | `\e[?117h` (DECECM off) via `PROMPT_COMMAND` when `$WT_SESSION` set — see `.bashrc` |
> | Windows Terminal (PowerShell) | Same BCE cause | `$([char]27)[?117h` written before each prompt render — see `$PROFILE` |
> | VS Code (PowerShell) | Overflow: bg bleeds into wrapped line | `\e[K\n\e[49m\e[2K` injected into Starship's prompt string — see `$PROFILE` |
> | VS Code (WSL bash) | Same overflow cause | `\e[K` + `\e[49m\e[2K` injected into PS1 via `PROMPT_COMMAND` — see `.bashrc` |
>
> All fixes are wired in at install time. Upstream BCE tracking: [#19747](https://github.com/microsoft/terminal/discussions/19747), [#19736](https://github.com/microsoft/terminal/issues/19736).


### Select at install time

```bash
# Interactive prompt (when --interactive is passed)
sudo ./init-dotfiles.sh install user alice --interactive

# Non-interactive
sudo ./init-dotfiles.sh install user alice --starship-template moir
```

Windows → see [README.md — Windows setup](../README.md#windows-setup)

### Switch template after install

```bash
set-theme --theme monokai --starship-template nerd-font
```

The `--starship-template` flag re-renders the active theme with the new layout and saves the choice. Subsequent `set-theme` calls without `--starship-template` use the saved template.

---

## How it works

```
palettes.json  +  roles.json
       │                │
       │   (merged at   │
       │    install)    │
       └────────┬───────┘
                ▼
          _apply_theme
         (single Python call)
                │
    ┌───────────┼─────────────┐
    ▼           ▼             ▼
starship.toml  .dircolors  git/theme.conf
```

**`palettes.json`** — checked into the repo at `src/.config/palettes.json`. Contains the actual hex color values for every theme and flavor (`accent1: "#ff6188"`, etc.). Generated by the repo owner from live Neovim plugin Lua files using `python3 src/get-colors.py --export`. Users never need to regenerate it.

**`roles.json`** — checked into the repo at `src/.config/roles.json`. Maps semantic roles (`SEG0`, `DC_DIR`, `GC_ADDED`, …) to palette color names (`accent1`, `blue`, …) for each theme. This is the "design intent" — which color in the palette plays which visual role. Edited by hand when adding or tuning a theme.

**`set-theme`** — defined in `.bashrc`. Reads both files, resolves names→hex, and renders all configured theme targets in one Python call:

| Template | Output | Color format |
|----------|--------|--------------|
| `~/.config/starship/<active-template>.toml` | `~/.config/starship.toml` | hex `#rrggbb` |
| `~/.config/dircolors-template` | `~/.dircolors` | 24-bit ANSI `38;2;R;G;B` |
| `~/.config/gitcolors-template` | `~/.config/git/theme.conf` | quoted hex `"#rrggbb"` |
| `~/.config/lazygit/config-template.yml` | `~/.config/lazygit/config.yml` | hex `"#rrggbb"` |
| `~/.config/yazi/theme-template.toml` | `~/.config/yazi/theme.toml` + `~/.config/yazi/starship.toml` | hex `"#rrggbb"` (1-line Starship derived from active template) |
| `~/.config/bat/theme-template.tmTheme` | `~/.config/bat/themes/dotfiles-<theme>-<flavor>.tmTheme` + `bat/config` + `yazi/bat-theme.lua` | TextMate XML hex `#rrggbb` |
| `~/.config/eza/theme-template.yml` | `~/.config/eza/theme.yml` | YAML hex `"#rrggbb"` |
| *(derived from roles)* | `~/.config/osc-palette.sh` | live OSC 4/10/11/12 terminal bg/fg/cursor + 16 ANSI colors |

The separator glyph (`{{SEP_TRANS}}`, U+E0B0) and prompt character (`{{PROMPT_CHAR}}`, `|` for user / `_` for root) are injected automatically. The active template is read from `~/.config/dotfiles-starship-template`.

**Usage:** `set-theme --theme NAME [--flavor NAME] [--starship-template NAME]`. Validates the theme/flavor against `palettes.json`, writes `~/.config/nvim/theme.lua` (read by Neovim on startup), then renders all templates.

---

## File map

```
repo/
└── src/
    ├── get-colors.py              ← palette viewer + JSON exporter
    ├── COLORS.md                  ← human-browsable color reference (generated, committed)
    ├── .assets/
    │   └── swatches/               ← per-hex PNG swatches for COLORS.md (generated, committed)
    └── .config/
        ├── roles.json             ← role→colorname mappings (hand-edited)
        ├── palettes.json          ← all hex values (generated, committed)
        ├── starship/
        │   ├── powerline.toml     ← powerline segments (NF icons)
        │   ├── pills.toml         ← pill-shaped modules
        │   ├── nerd-font.toml     ← comprehensive NF icons, fill-separated
        │   ├── dracula.toml       ← badge-style with fill separator
        │   ├── seeker.toml        ← two-line with right border
        │   ├── moir.toml          ← dense powerline + right-side modules
        │   ├── sanmue.toml        ← two-line flat-bg, Power10k-inspired
        │   └── sepan.toml         ← powerline segments, full module coverage
        ├── dircolors-template     ← ls color template
        ├── gitcolors-template     ← git / delta color template
        ├── lazygit/
        │   └── config-template.yml ← lazygit gui.theme + delta diffRenderers template
        ├── yazi/
        │   ├── yazi.toml          ← yazi main config (`mtime` linemode, `1:3:4` ratio, git/repo-status fetchers, whatchanged/bat previewers)
        │   ├── keymap.toml        ← yazi plugin keybindings
        │   ├── init.lua           ← yazi plugin setup, `Entity:icon()` row-color inheritance (matches `eza`), `bat-theme.lua` & `starship.toml` loader
        │   ├── delta-wrapper.sh   ← strips --no-gitconfig for whatchanged.yazi so delta uses active theme
        │   ├── theme-template.toml ← yazi UI + filetype color template
        │   └── plugins/vertical-layout.yazi/main.lua ← auto-vertical (< 100 cols) + `Alt+v` layout toggle
        ├── bat/
        │   └── theme-template.tmTheme ← TextMate XML template for bat + bat.yazi
        ├── eza/
        │   └── theme-template.yml ← eza file/git/perms theme template
        └── nvim/
            └── init.lua           ← Neovim + all theme plugins

deployed to ~/.config/
├── palettes.json                  ← copied from repo at install
├── roles.json                     ← copied from repo at install
├── dotfiles-starship-template     ← active template name (e.g. "powerline")
├── starship/                      ← copied from repo at install
│   ├── powerline.toml
│   ├── pills.toml
│   ├── nerd-font.toml
│   ├── dracula.toml
│   ├── seeker.toml
│   ├── moir.toml
│   ├── sanmue.toml
│   └── sepan.toml
├── dircolors-template             ← copied from repo at install
├── gitcolors-template             ← copied from repo at install
├── starship.toml                  ← rendered by set-theme
├── git/
│   └── theme.conf                 ← rendered by set-theme, loaded via [include]
├── lazygit/
│   ├── config-template.yml        ← copied from repo at install
│   └── config.yml                 ← rendered by set-theme
├── yazi/
│   ├── yazi.toml / keymap.toml / init.lua / delta-wrapper.sh
│   ├── theme-template.toml        ← copied from repo at install
│   ├── theme.toml                 ← rendered by set-theme
│   ├── starship.toml              ← derived 1-line Starship header for starship.yazi
│   ├── bat-theme.lua              ← active bat theme name for bat.yazi
│   └── plugins/                   ← installed via ya pkg add
├── bat/
│   ├── theme-template.tmTheme     ← copied from repo at install
│   ├── config                     ← rendered by set-theme (--theme + --decorations=always)
│   └── themes/dotfiles-*.tmTheme  ← rendered for unbundled themes + compiled via background bat cache --build
├── eza/
│   ├── theme-template.yml         ← copied from repo at install
│   └── theme.yml                  ← rendered by set-theme
├── osc-palette.sh                 ← rendered OSC 4/10/11/12 script sourced by .bashrc
└── nvim/
    └── theme.lua                  ← written by set-theme, read by init.lua

~/.dircolors                       ← rendered by set-theme (in $HOME, not .config)
```

---

## Color roles reference

Each role key lives under `"_roles"` in `roles.json`. `render-theme.py` resolves the role name → palette color name → hex value and substitutes it into the relevant template. Output targets:

| Target | Format | Template file |
|--------|--------|--------------|
| `starship.toml` | `#rrggbb` | `starship/<name>.toml` |
| `.dircolors` | `38;2;R;G;B` | `dircolors-template` |
| `git/theme.conf` | `"#rrggbb"` (quoted) | `gitcolors-template` |
| `git/theme.conf` (delta section) | computed / bat name | `gitcolors-template` |
| `lazygit/config.yml` | hex + blended bg | `lazygit/config-template.yml` |
| `yazi/theme.toml` | hex + blended surface + contrast fg | `yazi/theme-template.toml` |
| `bat/themes/dotfiles-<theme>-<flavor>.tmTheme` | TextMate XML hex | `bat/theme-template.tmTheme` |
| `eza/theme.yml` | YAML hex | `eza/theme-template.yml` |
| `osc-palette.sh` | OSC 4/10/11/12 shell script | *(computed from roles)* |

### Starship prompt roles → `{{COLOR_*}}`

The user/host pill uses `COLOR_SURFACE` (derived from `BG` + `TEXT`) and `TEXT`, colored separately from the `SEG` array. `SEG0`–`SEG6` color the rest of the prompt — because every template's stats line (row 1: shell/memory/cpu/disk/duration/battery cluster) and main line (row 2: os/dir/git/lang/tools/time) both draw from the same seven-slot palette, most `SEG` indices carry **two** meanings depending which line is rendering. `SEG5` is the exception: it's a spare vivid-accent slot with no module assigned yet (see below).

| Role | Placeholder | What it colors |
|------|-------------|----------------|
| `BG` | `{{COLOR_BG}}` | Theme identity background (also pushed to terminal via OSC 11; used as dark text on bright pills) |
| *(computed)* | `{{COLOR_SURFACE}}` | Elevated pill background (`BG` blended 14% toward `TEXT`) — keeps `sanmue` and user/host pills visibly distinct from the live OSC 11 terminal background |
| `TEXT` | `{{COLOR_TEXT}}` | Text inside the user/host pill and `nerd-font` user/host text (contrasts with `BG`/`COLOR_SURFACE`) |
| `SEG0` | `{{COLOR_SEG0}}` | Main line: `os` · Stats line: `shell`/`sudo`/`shlvl`/`env_var` |
| `SEG1` | `{{COLOR_SEG1}}` | Main line: `dir` · Stats line: `memory` |
| `SEG2` | `{{COLOR_SEG2}}` | Main line: `git` · Stats line: `cpu` |
| `SEG3` | `{{COLOR_SEG3}}` | Main line: `lang` · Stats line: `disk` |
| `SEG4` | `{{COLOR_SEG4}}` | Main line: `tools` (docker/terraform/conda/gcloud/aws) · Stats line: `duration` (`cmd_duration`) |
| `SEG5` | `{{COLOR_SEG5}}` | **Spare** — no module assigned yet. Defined in every template (`color_seg5`) but currently unreferenced by any module. Historically this was the muted/neutral "leftover" slot; that convention now lives at `SEG6` instead. |
| `SEG6` | `{{COLOR_SEG6}}` | Main line: `time` · Stats line: `battery`/`status`/`jobs` — took over from `SEG5`. Pick a low-ranked, low-saturation color here (the muted-neutral convention every theme's old `SEG5` followed — see [When hex differences are enough](#when-hex-differences-are-enough)). |
| `FG` | `{{COLOR_FG}}` | Foreground text on SEG0–SEG6 pills |
| `OK` | `{{COLOR_OK}}` | `❯` prompt character — last command succeeded |
| `ERR` | `{{COLOR_ERR}}` | `❯` prompt character — last command failed |
| `WARN` | `{{COLOR_WARN}}` | `❯` prompt character — vim replace/visual mode |

For the actual resolved hex per theme/flavor, see `COLORS.md` — its Elements table carries these same two legend rows (`*(main line)*` / `*(stats line)*`) directly above each flavor's swatches.

> **Starship template rule (live OSC 11 background):** Because `set-theme` pushes `COLOR_BG` to the terminal's own background, never paint bare terminal text with `fg:color_bg` (use `fg:color_text`, as in `nerd-font.toml`) and never paint pill backgrounds or their caps with `color_bg` (use `color_surface = "{{COLOR_SURFACE}}"` instead, keeping `color_bg` only for `fg:color_bg` dark text on bright `color_seg*` pills).

### Dircolors roles → `{{DC_*}}`

Hex values are converted to 24-bit ANSI `38;2;R;G;B` before substitution.

| Role | Placeholder | What it colors |
|------|-------------|----------------|
| `DC_DIR` | `{{DC_DIR}}` | Directories |
| `DC_LINK` | `{{DC_LINK}}` | Symbolic links |
| `DC_EXEC` | `{{DC_EXEC}}` | Executables (`chmod +x`) |
| `DC_SOURCE` | `{{DC_SOURCE}}` | Source code (`.py`, `.go`, `.rs`, `.ts`, …) |
| `DC_TEXT` | `{{DC_TEXT}}` | Config & text (`.yaml`, `.toml`, `.md`, `.env`, …) |
| `DC_IMAGE` | `{{DC_IMAGE}}` | Images (`.png`, `.jpg`, `.svg`, …) |
| `DC_MEDIA` | `{{DC_MEDIA}}` | Audio & video (`.mp4`, `.mp3`, `.mkv`, …) |
| `DC_ARCHIVE` | `{{DC_ARCHIVE}}` | Archives (`.zip`, `.tar.gz`, `.deb`, …) |
| `DC_DOC` | `{{DC_DOC}}` | Documents (`.pdf`, `.docx`, `.pptx`, …) |
| `DC_DIMMED` | `{{DC_DIMMED}}` | Unimportant files (`.pyc`, `.log`, `.swp`, …) |

### Git / delta roles → `{{GC_*}}`

Written as `"#rrggbb"` (quoted) into the gitconfig include file for git's own coloring, and also used as inputs to the computed delta placeholders below.

| Role | Placeholder | Where it appears |
|------|-------------|-----------------|
| `GC_ADDED` | `{{GC_ADDED}}` | `git status` added files |
| `GC_CHANGED` | `{{GC_CHANGED}}` | `git status` modified files |
| `GC_UNTRACKED` | `{{GC_UNTRACKED}}` | `git status` untracked files |
| `GC_BRANCH` | `{{GC_BRANCH}}` | Branch name; `git log` decorations; delta file headers |
| `GC_REMOTE` | `{{GC_REMOTE}}` | Remote branch names in `git log` |
| `GC_TAG` | `{{GC_TAG}}` | Tag decorations in `git log` |
| `GC_OLD` | `{{GC_OLD}}` | Delta minus line numbers and blended removed-line background (`{{GC_MINUS_BG}}`) |
| `GC_NEW` | `{{GC_NEW}}` | Delta plus line numbers and blended added-line background (`{{GC_PLUS_BG}}`) |
| `GC_META` | `{{GC_META}}` | Delta hunk headers and unchanged line numbers |
| `GC_FRAG` | `{{GC_FRAG}}` | Delta hunk border and line-number gutter; `git log` stash decorations |

> **Note:** `[color "diff"]` is intentionally omitted from `gitcolors-template`. Setting 24-bit hex colors in `[color "diff"]` causes `git diff` to emit truecolor ANSI codes before piping to `delta`, which disables `delta`'s syntax highlighting and `plus-style`/`minus-style` backgrounds. Keeping git's default 16-color diff output lets `delta` own diff coloring cleanly while preserving `diff.colorMoved = default`.

### Delta computed placeholders

These are **not** stored in `roles.json` — `render-theme.py` derives them automatically at render time from the GC roles above. They appear only in `gitcolors-template` under `[delta "theme-colors"]`.

| Placeholder | How it is computed | What it colors in delta |
|-------------|-------------------|------------------------|
| `{{GC_PLUS_BG}}` | `GC_NEW` blended 15% into `BG` | Added-line background (normal) |
| `{{GC_PLUS_EMPH_BG}}` | `GC_NEW` blended 30% into `BG` | Added-line background (emphasized) |
| `{{GC_MINUS_BG}}` | `GC_OLD` blended 15% into `BG` | Removed-line background (normal) |
| `{{GC_MINUS_EMPH_BG}}` | `GC_OLD` blended 30% into `BG` | Removed-line background (emphasized) |
| `{{DELTA_SYNTAX_THEME}}` | Official built-in `bat`/`delta` theme when `_delta.syntax_theme` is bundled (`Catppuccin *`, `gruvbox-*`, `Monokai Extended` / `Monokai Extended Light`); otherwise our generated `dotfiles-<theme>-<flavor>` `.tmTheme` (or `TwoDark`/`GitHub` in standalone git-only renders) | bat/delta syntax highlighting theme for code text inside hunks |

### Lazygit, Yazi, bat & eza — automatic derivation (no extra `roles.json` keys)

`lazygit`, `yazi`, `bat` (including `bat.yazi` previews), and `eza` require **no extra keys in `roles.json`**. Adding a new theme's standard `BG`/`TEXT`/`FG`/`SEG0`–`SEG6`/`OK`/`WARN`/`ERR`/`DC_*`/`GC_*` roles automatically themes all four on every `set-theme`:

- **Lazygit (`config-template.yml` → `lazygit/config.yml`):** Borders (`GC_BRANCH`/`DC_DIMMED`/`WARN`), blended selection backgrounds (`GC_BRANCH`/`TEXT` over `BG`), unstaged color (`GC_OLD`), contrast-picked chip text (`_contrast_fg`), and `git.diffRenderers` using `delta`.
- **Yazi (`theme-template.toml` → `yazi/theme.toml` + `yazi/starship.toml`):** `[mgr]`, `[indicator]`, `[tabs]`, `[mode]`, `[status]`, dialogs (`[which]`, `[confirm]`, `[spot]`, `[notify]`, `[pick]`, `[input]`, `[cmp]`, `[tasks]`, `[help]`), and `[filetype]` rules matching `dircolors-template` (`DC_*`) 1:1. `Entity:icon()` in `init.lua` inherits each row's `[filetype]` color (matching `eza`), and `[indicator].current` uses a subtle tinted `YZ_SEL_BG` so rows keep their filetype colors. Accent pill foregrounds (`YZ_ON_ACCENT`/`OK`/`WARN`/`ERR`) are chosen automatically via WCAG 2.1 `_contrast_fg()` between the theme's own `FG` and `TEXT`. `yazi/starship.toml` is automatically derived from the active Starship template (Row 2 only, `$fill` replaced with `" "` so `starship.yazi` never overflows, `add_newline = false`).
- **bat, `bat.yazi` & `git-delta` syntax sync (`theme-template.tmTheme` → `bat/themes/dotfiles-<theme>-<flavor>.tmTheme`):** Uses the official built-in `bat`/`delta` theme directly when `_delta.syntax_theme` is bundled (`catppuccin`, `gruvbox`, `monokai`); for all other themes (`tokyonight`, `kanagawa`, `flexoki`, `ayu`, `bamboo`, `bearded`, `oasis`, `onedarkpro`), generates `dotfiles-<theme>-<flavor>.tmTheme` from `BG`, `TEXT`, `DC_DIMMED`, `SEG0`–`SEG5`, `OK`, `WARN`, `ERR` and wires it into `bat/config` (`--decorations=always`), `yazi/bat-theme.lua`, and `git-delta` (`DELTA_SYNTAX_THEME`). Stale `dotfiles-*.tmTheme` files are pruned; `set-theme` skips `bat cache --build` on built-in themes (removing stale `themes.bin`) and runs it in the background when a custom `.tmTheme` is generated.
- **eza (`theme-template.yml` → `eza/theme.yml`):** Maps `filekinds`, `perms`, `size`, `users`, `links`, `git`, and `git_repo` directly from `DC_*`, `GC_*`, `TEXT`, `OK`, `WARN`, `ERR`.
- **Live OSC 4/10/11/12 terminal sync (`~/.config/osc-palette.sh`):** Generated by `render-theme.py` (`--osc-output`) and sourced by `.bashrc` on shell startup, `set-theme`, and cross-terminal `PROMPT_COMMAND` mtime sync, pushing `BG` (OSC 11), `TEXT` (OSC 10), cursor (OSC 12), and ANSI slots `0`–`15` (OSC 4) to any OSC-capable terminal (Termius, Alacritty, WezTerm, Kitty, Ghostty, Tabby, Windows Terminal, iTerm2) — giving Lazygit, Yazi, `bat`, and `git-delta` the active flavor's exact background and ANSI palette over SSH.
- **WCAG 2.1 contrast floor (`_ensure_contrast()`):** Because live OSC 11 sets the real flavor `BG`, `render-theme.py` applies a hue-preserving lightness floor to `DC_*` dircolors, `eza`, Yazi, and OSC ANSI foreground roles (`>= 4.5:1` for normal text, `>= 3.0:1` for `DC_DIMMED`/`BORDER`/`ANSI_8`). Colors that already meet the floor (such as `catppuccin/mocha`) remain byte-for-byte untouched; soft light-theme pastels or dark accents are nudged in lightness only so every theme keeps its signature hue while staying legible.

### Accent-blend export option

Some themes' Neovim plugin source reuses the same accent hex across two or more flavors, so those flavors render visually identical in the prompt/dircolors/git except for the username/hostname pill. This isn't always whole-theme — `bearded` has 63 flavors but only 19 distinct `SEG0` values, e.g. `arc`/`arc-blueberry`/`arc-eggplant`/`arc-eolstorm`/`arc-reversed` plus six `black-&-*` variants (11 flavors total) all share one `SEG0`, even though most of bearded's other flavors don't collide with anything.

`get-colors.py --export --blend` detects and fixes this per-theme, per-**flavor** (no hardcoded theme or flavor list — any future collision is caught automatically), using a sequential dedup: flavors are walked in sorted order, and the *first* flavor to use a given `SEG0` hex is left completely untouched (the "canonical" holder of that color) — every *later* flavor resolving the same `SEG0` gets every `SEG` slot (however many entries that theme's `SEG` array has — `SEG0-6` now that `SEG6` exists)/`OK`/`ERR`/`WARN` reshaded to a color of its own. This is why `bearded/arc` (the alphabetically-first of its cluster) keeps its original `#E35535` while `arc-blueberry`/`arc-eggplant`/etc. each get a distinct shade.

Any `DC_*`/`GC_*` (dircolors/git-diff) role that reuses one of the reshaded color names is reshaded to the same new entry too — e.g. if a theme's `OK` and `DC_EXEC` both point at `accent4`, both get pointed at the same `accent4__blend` once, not two independently-blended results. Without this, a duplicate flavor would show its dircolors/git-diff output still in the stale, still-colliding shade even after its prompt colors were fixed.

The dedup also chains correctly: if an *earlier* flavor's blend result happens to land on some *later* flavor's still-untouched original color, that later flavor gets flagged and reshaded too — detection and blending aren't two independent passes for exactly this reason (a `seen`-colors set is updated with each flavor's *actual* resulting color as it's decided, not just the raw extracted values up front).

Every flavor `--blend` looks at (any flavor with a valid `BG` and `SEG0`) gets a `"_blended": true|false` flag written directly into its entry in `palettes.json` — `true` if it was reshaded, `false` if it was left as the canonical/untouched holder of its color. This makes the outcome directly inspectable from the JSON without recomputing which flavors collided.

Each accent's hue and saturation are never touched — only *lightness* changes, ranked **inversely** by each flavor's own `BG` lightness *relative to the theme's own min/max* (darker `BG` → brighter accent, lighter `BG` → deeper accent, mapped across `_ACCENT_LIGHTNESS_RANGE = (0.35, 0.75)` in `get-colors.py`) and clamped by WCAG 2.1 contrast against that flavor's `BG` (`>= 4.5:1` for normal accents, `>= 3.0:1` for `DC_DIMMED`). Two earlier approaches were tried and rejected: a plain RGB blend toward `BG` mostly just dimmed the accent uniformly, and rotating the accent's *hue* toward `BG`'s hue gave real per-flavor spread but visibly drifted colors across hue families (e.g. a blue accent shifting toward pink/purple) — both defeat the point of a theme's identity color staying recognizable. Without `--blend`, `--export` still detects and warns about which flavors would be affected but leaves `palettes.json` unchanged (non-breaking default).

When hand-picking roles in `roles.json`, avoid assigning background, border, or diff-tint tokens (e.g. `panel_border`, `black`, `diff_add`, `blue7`) to foreground roles (`DC_*`, `GC_*`, `SEG*`) — prefer real foreground palette tokens with clear contrast against `BG`. See [Color selection philosophy](#color-selection-philosophy) for the manual alternative and [Managing palettes.json](#managing-palettesjson) for the command.

### Accent Ranking — objective per-color usage

`COLORS.md`'s **Accent Ranking** table (one per theme, generated by every `--export`) answers a different question than the blend option above: not "are two flavors' colors identical," but "how important is this specific color to the real theme, right now." It's the tool to reach for **before** hand-picking which palette color backs `SEG0`, `OK`, `DC_DIR`, etc. — see step 2 of [Adding a new theme](#adding-a-new-theme--step-by-step), which now leads with this instead of guessing from key names.

The mechanism (full detail in [Managing palettes.json](#managing-palettesjson)): headless Neovim loads the real theme/flavor, every highlight group's resolved color is read back via `nvim_get_hl`, and each palette color's rank is the sum of the importance-tier weights of every group that actually renders it. This only needs a theme's `_nvim` metadata and *some* extracted palette — it works even before any `_roles` mapping exists, which is exactly the point: it gives you the theme's own answer to "what matters here" before you've written a single role key.

**How to read it when choosing roles:**

- **High rank = the theme itself treats this color as important** (core syntax, `Normal`, diagnostics). These are your `SEG0`–`SEG4`/`OK`/`ERR`/`WARN` candidates — pick the ones whose hue matches the semantic role you need (still need eyes for "which one is red," rank alone doesn't know hue).
- **Low rank = present in the palette but barely rendered** (rarely-used UI chrome, a background gradation, an unused leftover). These are exactly the muted/neutral colors that pattern-match the `SEG6` convention documented in [Color selection philosophy](#color-selection-philosophy) — every theme investigated puts a low-saturation, low-rank color there rather than a 7th vivid accent. (`SEG5` is a spare vivid-accent slot instead — see the `SEG5`/`SEG6` rows in [Color roles reference](#color-roles-reference).)
- **`Used: no`** on a high-rank color is a signal worth noticing — it means the real theme leans on that color heavily, but this repo's `_roles` doesn't reference it at all yet. Worth a second look before finalizing a mapping.

**Highlight-group tiers** — the `Group Tier` column reflects the *best* (lowest-number) tier of any highlight group that renders that color; a color's actual `Rank` is the *summed* weight of every group that renders it, so two colors can show the same Group Tier badge while ranking very differently (see [Rank vs. Group Tier](#rank-vs-group-tier) below). This list is hand-classified once in `get-colors.py` (`_TIER1_GROUPS`/`_TIER2_GROUPS`/`_group_tier_weight`/`_group_tier_number`) and reused for every theme — it's about what the highlight group itself controls, not any one theme's opinion. Not derived from `:hi link` chains (see above — no signal there for modern themes).

| Tier | Weight | Groups |
|---|---|---|
| 1 (most important) | 5 | `Normal`, `Error`, `ErrorMsg`, `String`, `Comment`, `Function`, `Type`, `Statement`, `Identifier`, `Constant`, `Special`, `Keyword`, `Number`, `Boolean`, `PreProc`, `Todo`, `Underlined`, `Title`, `Directory` |
| 2 | 3 | `DiagnosticError`/`Warn`/`Info`/`Hint`, `Search`, `IncSearch`, `Visual`, `VisualNOS`, `StatusLine`, `StatusLineNC`, `Pmenu`, `PmenuSel`, `CursorLine`, `CursorLineNr`, `LineNr`, `MatchParen`, `NonText`, `SpecialKey`, `WinSeparator`, `TabLine`, `TabLineSel`, `Folded`, `SignColumn`, `DiffAdd`/`Change`/`Delete`/`Text`, `GitSignsAdd`/`Change`/`Delete`, and any Treesitter capture group (`@*`) |
| 3 (least important, default) | 1 | Everything else — no explicit list, it's the fallback for any group not in Tier 1 or 2 |

#### Rank vs. Group Tier

`Group Tier` is a one-glance summary — it doesn't capture *how many* groups render a color, only the best one. `Rank` is driven by the full sum. Two colors can both show "Tier 1" because each is rendered by at least one Tier 1 group (e.g. both back `Normal`), but if one of them is *also* rendered by five more Tier 2/3 groups and the other isn't, their summed scores — and ranks — will differ substantially despite the identical badge. Read `Group Tier` as "at least this important somewhere," and `Rank` as the real answer to "how important overall."

---

## Color selection philosophy

This explains *why* colors are assigned the way they are, so future theme integrations don't start from scratch.

### The identity anchor problem

Neovim themes are visually distinct for one primary reason: their **editor background color**. You can tell catppuccin mocha from catppuccin frappe at a glance because mocha is warm purple-dark and frappe is slate blue-dark. The accent colors (red, green, blue etc.) are nearly identical between dark flavors of the same theme.

The prompt/gc/dc color system has the same problem: if you map `SEG0` to `red` for all catppuccin flavors, the user/host pill looks almost the same in mocha, frappe, and macchiato because their `red` hex values differ by only a few points.

**Solution:** `BG` maps to the editor background color. The user/host pill background *is* the editor background, so the prompt immediately reflects the theme's visual identity. `TEXT` maps to the editor body text (guaranteed by the theme to contrast with `BG`).

### How per-flavor `_roles` creates gc/dc differentiation

For themes where all accents are identical between flavors (tokyonight night vs storm share *every* accent hex value), we use **different color name choices** for the same semantic role:

- night `DC_DIR`: `cyan` (#7dcfff — light ice-blue)
- storm `DC_DIR`: `teal` (#1abc9c — saturated green-teal)

Both colors exist in both palettes with the same hexes, but by *choosing* different names per flavor, the rendered output differs in hue.

As of the `--blend` export flag (see [Accent-blend export option](#accent-blend-export-option)), this class of problem can also be handled automatically: `get-colors.py --export --blend` finds any *flavor* that duplicates an earlier flavor's `SEG0` — not just whole-theme reuse — and reshades that flavor's `SEG0-6`/`OK`/`ERR`/`WARN` to a lighter or darker version of themselves, ranked by its own `BG`. The first flavor to use a color is always left untouched; only later duplicates get reshaded. Hue/saturation never move, so a status color stays the same recognizable red/green/yellow, just a different shade. The manual technique above is still worth reaching for when you want a deliberately different color *family* per flavor (not just a lighter/darker shade of the same accent), or when a subtler/stronger distinction than the default lightness range produces is desired.

For themes where accents differ subtly (catppuccin dark flavors), we anchor each flavor to a **different color family** for the navigation/link roles:

| Flavor | DC_DIR/GC_BRANCH | DC_LINK/GC_FRAG | Identity |
|--------|-----------------|----------------|---------|
| mocha | sapphire (blue-cyan) | mauve (lavender-purple) | warm purple |
| macchiato | sky (light cyan) | lavender (blue-purple) | cool navy |
| frappe | teal (green-cyan) | blue (soft blue) | slate |
| latte | sapphire | mauve | naturally distinct (light theme) |

### When hex differences are enough

Themes where shared `_roles` gives sufficient differentiation:

- **Monokai** — 7 filters have deliberately distinct backgrounds and accent palettes (machine is electric-blue-tinted, ristretto is warm/desaturated, spectrum is near-black with vivid accents). The `BG` pill carries the identity difference automatically. Only 6 accents exist in the theme's own source (`accent1`–`accent6`), and `accent3` is already claimed by `WARN`/`DC_TEXT`/`GC_TAG`/`GC_META` — so `SEG6` (time/battery, formerly `SEG5`'s job) uses `dimmed1`, a muted neutral, instead of stretching to a 7th theme-native accent.
- **Bearded** — 63 flavors with very different palettes per flavor. The shared role names resolve to completely different hex values.
- **Gruvbox** — dark vs light is structurally different (even without per-flavor roles, the `BG` hex contrast is extreme: `#282828` vs `#fbf1c7`).
- **Flexoki** — dark `bg` = `#100F0F` (near-black), light `bg` = `#FFFCF0` (warm paper). Same role name, completely different hex.

### Applying this to a new theme

0. Add the theme's `_nvim` metadata (and one flavor stub) to `roles.json`, run `--export`, and read that flavor's **Accent Ranking** table in `COLORS.md` (see [Accent Ranking — objective per-color usage](#accent-ranking--objective-per-color-usage)) — this gives an objective, real-usage-ranked view of the palette *before* any role is authored, so steps 1–5 below are picks informed by rank, not blind key-name guessing.

> **Prefer generating `PICK-ROLES.md`** (step 2.5 of [Adding a new theme](#adding-a-new-theme--step-by-step)) over doing steps 1–6 below by hand — it applies this same rank+hue reasoning mechanically, per flavor, and stages the result as an editable table for a human to review before anything is written to `roles.json`. Steps 1–6 are still the reasoning `PICK-ROLES.md` automates, useful to know for judging its output or picking manually on a small/single-flavor theme.
1. Find the nvim `Normal` bg key → that's `BG` (Accent Ranking's top few rows are usually `Normal`'s fg/bg — cross-check against the swatch)
2. Find the nvim `Normal` fg key → that's `TEXT`
3. Set `FG` = same key as `BG` (dark text on bright accent pills works for both dark and light themes)
4. If flavors share accent hex values → use per-flavor `_roles` with different color name choices (or run `--export --blend` for an automatic, no-authoring alternative — see [Managing palettes.json](#managing-palettesjson))
5. If flavors have genuinely different accent palettes → shared `_roles` is fine, `BG` carries the identity
6. For `SEG0`–`SEG5`/`OK`/`ERR`/`WARN`: prefer Accent Ranking's higher-ranked colors, matched by hue to the semantic role you need (`SEG5` has no module of its own yet — it's a spare vivid-accent slot). For `SEG6`: prefer a low-ranked, low-saturation color — matches the muted-neutral pattern every existing theme's own `time`/`battery` slot follows (see [When hex differences are enough](#when-hex-differences-are-enough)).

**Per-flavor `_roles` only needs the keys that differ.** `render-theme.py`/`get-colors.py` deep-merge a flavor's `_roles` on top of its theme's `_roles` (flavor keys win, everything else is inherited) — a flavor override is **not** a full replacement. So when adding a new flavor to an existing theme, don't copy the theme's entire `_roles` block into the flavor and tweak a value; write only the keys that actually differ (usually just `SEG`, plus whichever `DC_*`/`GC_*` roles carry that flavor's identity-anchor color). See `onedarkpro`/`catppuccin`/`tokyonight` in `roles.json` for the pattern — each flavor's `_roles` is a handful of keys, not a 27-key copy.

### Delta diff colors — the structural / syntax split

Delta has two separate color layers and they are owned by different systems:

**Structural colors (owned by our palette):**

| Delta option | Source |
|---|---|
| `plus-style` / `minus-style` background | 15% blend of `GC_NEW`/`GC_OLD` into `BG` |
| `plus-emph-style` / `minus-emph-style` background | 30% blend (stronger, for emphasized hunks) |
| `line-numbers-plus/minus-style` | `GC_NEW` / `GC_OLD` |
| `line-numbers-zero-style` | `GC_META` |
| `line-numbers-left/right-style` | `GC_FRAG` |
| `file-style` / `file-decoration-style` | `GC_BRANCH` |
| `hunk-header-style` / `hunk-header-decoration-style` | `GC_META` / `GC_FRAG` |

These are written into `[delta "theme-colors"]` in `git/theme.conf` by `render-theme.py` at every `set-theme` call. The backgrounds are computed (not stored in roles) by blending the relevant GC color into BG at the given alpha.

**Syntax highlighting (owned by delta/bat):**

The code text *inside* each diff hunk is syntax-highlighted by delta using a `bat` theme, written as `syntax-theme = <name>` into `[delta "theme-colors"]` and shared with `bat` / `bat.yazi`.

`render-theme.py` uses a hybrid strategy so both `bat` (Yazi previews) and `git-delta` always stay in sync with zero missing-theme warnings:

- **Bundled themes** (`catppuccin`, `gruvbox`, `monokai` — with `monokai/light` auto-upgrading to `Monokai Extended Light`): uses the official built-in `bat`/`delta` theme from `_delta.syntax_theme` directly (`Catppuccin Mocha`, `gruvbox-dark`, `Monokai Extended`, etc.) and prunes any stale `dotfiles-*.tmTheme`.
- **Unbundled themes** (`tokyonight`, `kanagawa`, `flexoki`, `ayu`, `bamboo`, `bearded`, `oasis`, `onedarkpro`): generates `dotfiles-<theme>-<flavor>.tmTheme` from the active palette roles (`BG`, `TEXT`, `DC_DIMMED`, `SEG0`–`SEG5`, `OK`, `WARN`, `ERR`), compiles it into `bat`'s theme cache (`bat cache --build`), and wires `dotfiles-<theme>-<flavor>` into `bat/config`, `yazi/bat-theme.lua`, and `git-delta` (`DELTA_SYNTAX_THEME`). Standalone git-only renders without a `bat` config directory fall back to `TwoDark` (dark `BG`) or `GitHub` (light `BG`).

**Implication for new components:** any diff-related component you add can reuse the existing `GC_*` colors. The background blending helpers (`_blend_hex`, `_is_dark`) in `render-theme.py` are available for deriving subtle tints from any existing role.

### nvim-only flavors

Some flavors cannot provide static hex colors because their palettes are computed at runtime in Lua (e.g. tokyonight `day`, which inverts the `night` palette via `Util.invert()`). These are registered in `roles.json` and `palettes.json` with only `_delta` metadata and no color entries.

When `render-theme.py` encounters a flavor with an empty palette it:
1. Still writes `nvim/theme.lua` (so Neovim gets the correct colorscheme)
2. Checks for a `_terminal_fallback` key (see below) — if present, uses that flavor's terminal colors
3. Otherwise skips all template rendering (starship, dircolors, git/theme.conf) with a warning
4. Exits successfully — the previous terminal colors remain active (or fallback colors are applied)

This means `set-theme --theme tokyonight --flavor day` is valid and safe: Neovim switches to the day (light) colorscheme, and the Starship prompt/`ls`/`git` colors are re-rendered using the `moon` fallback.

**`_terminal_fallback`** — specify another flavor of the same theme to use for terminal rendering when the selected flavor has no static palette:

```json
"day": {
  "_delta": { "syntax_theme": "tokyonight_day" },
  "_terminal_fallback": "moon"
}
```

`render-theme.py` will render starship, dircolors, and git templates using the fallback flavor's palette, but keep the original flavor's `_delta.syntax_theme` so bat/delta uses the correct highlighting in diffs. The nvim colorscheme is still set to `day`.

To add an nvim-only flavor without a fallback, add it to `roles.json` with only `_delta` (and optionally `_nvim` overrides if needed) and no `_roles`. Do not add color data to `palettes.json` — the empty-palette guard handles the rest.

### Flavor naming conventions

Most themes use simple flavor names (`dark`, `light`, `mocha`, `storm`). Gruvbox uses a compound naming scheme to encode both background and contrast in a single flavor string: `dark`, `dark-hard`, `dark-soft`, `light`. `init.lua` parses the suffix to derive `vim.o.background` and the `contrast` value passed to `require("gruvbox").setup()`. New themes that have both a dark/light axis and a contrast/density axis should follow the same `{bg}-{contrast}` pattern rather than adding a separate `variant_key`.

### Adding a color-able component (beyond prompt/gc/dc)

If you want to colorize a new terminal component (e.g. tmux status line, fzf colors, bat theme):

1. Add new placeholder keys to the relevant template (e.g. `{{COLOR_COMPONENT_KEY}}`)
2. Add corresponding role keys to `_roles` in `roles.json` (e.g. `"COMP_KEY": "accent5"`)
3. In `render-theme.py`'s `_apply_templates`, collect your new roles and call `_render_template` with a substitution dict
4. The same `BG`/`TEXT` roles are available — reuse them for any component that should reflect the theme identity
5. For per-flavor differentiation: add your new role to each flavor's `_roles` rather than the shared one

---

## Managing palettes.json

`palettes.json` is committed to the repo. It is **not** regenerated at install time — users just get the version the repo owner committed. This guarantees consistency across all installs.

`--export` also (re)generates two other committed files in the same run: `COLORS.md` (a human-browsable per-theme/flavor color reference — see the [Color roles reference](#color-roles-reference) section above for what each `SEG` slot means) and `.assets/swatches/*.png` (one small solid-color PNG per unique hex value, self-generated so `COLORS.md` shows real color swatches — GitHub's inline color-dot Markdown only renders inside issues/PRs/discussions, never inside repo files, so an image is the only way to show actual color there).

Each theme's `COLORS.md` section has up to four subsections, all linked from the nested table of contents: **Elements** (the `SEG0-6` prompt swatches), **DirColors** (the `DC_*` swatches), **GitColors** (the `GC_*` swatches), and **Accent Ranking**. DirColors and GitColors are separate tables — each only appears if that theme actually defines roles of that prefix. Accent Ranking scores every palette color by how it's *actually* used in the real theme — `get-colors.py` loads each theme/flavor in headless Neovim (reusing the same `theme.lua` dispatch mechanism `preview-themes.py` uses for its live previews) and reads back every highlight group's resolved color via `nvim_get_hl`. Each highlight group is weighted by a hand-classified importance tier (`_TIER1_GROUPS`/`_TIER2_GROUPS` in `get-colors.py` — core UI/legacy syntax groups outrank diagnostics/statusline chrome, which outrank everything else); a color's rank is the sum of the weights of every group that renders it. This is intentionally *not* derived from `:hi link` chains — modern Lua colorschemes set every highlight group's colors directly rather than linking to Vim's classic ~18 syntax groups, so there's no link signal to use (confirmed empirically: zero linked groups across monokai and tokyonight). The `Used` column is separate — it marks whether this repo's own `SEG`/`DC_*`/`GC_*` roles reference that color name, independent of its real-theme usage rank. If Neovim (or a theme's `_nvim` metadata) isn't available, that theme's Accent Ranking section is skipped with a note rather than failing the whole export.

### When to regenerate

- You added a new theme or flavor to `roles.json`
- A theme plugin updated and changed its color names
- You want to pick up new bearded flavor slugs
- You want to differentiate a theme whose flavors share every accent hex value (see the warning `--export` prints when this is detected; re-run with `--blend` to apply it — see [Accent-blend export option](#accent-blend-export-option))
- You're integrating a new theme and want an objective, real-usage-ranked view of its colors before hand-authoring `_roles` — see the new theme's Accent Ranking table in `COLORS.md` and [Adding a new theme](#adding-a-new-theme--step-by-step) step 0

### How to regenerate (repo owner only)

Make sure the Neovim plugins are up to date first:

```bash
nvim --headless "+Lazy! sync" +qa
```

Then run:

```bash
# From the repo root — writes src/.config/palettes.json, src/COLORS.md,
# and src/.assets/swatches/*.png automatically
python3 src/get-colors.py --export

# Or to a custom palettes.json path (COLORS.md/.assets/swatches still write
# next to that output path)
python3 src/get-colors.py --export --output /tmp/palettes-preview.json

# With automatic per-flavor accent differentiation: any flavor that
# duplicates an earlier flavor's SEG0 (whole-theme, like oasis/gruvbox,
# or a cluster within a theme, like bearded's arc/arc-blueberry/...
# group) gets SEG0-6/OK/ERR/WARN reshaded lighter/darker (hue/
# saturation untouched), ranked by that flavor's own BG. The first
# flavor to use a color is left untouched. Without --blend, --export
# still detects and warns about affected flavors but leaves the raw
# (possibly duplicate) hex values untouched.
python3 src/get-colors.py --export --blend
```

Inspect the output, then commit:

```bash
git add src/.config/palettes.json src/COLORS.md src/.assets/swatches
git commit -m "chore: refresh palettes.json and COLORS.md"
```

### Verifying extraction accuracy

Run this after any regeneration to confirm every color name referenced in `roles.json` actually resolves to a hex value in the extracted palette. Catches mismatched color names before they silently produce empty/fallback colors at theme-switch time.

```bash
# From the repo root — requires plugins installed (Lazy sync done)
python3 - << 'PYEOF'
import subprocess, json, os

REPO   = "."                                        # adjust if running from elsewhere
LAZY   = os.path.expanduser("~/.local/share/nvim/lazy")
script = f"{REPO}/src/get-colors.py"
roles  = json.load(open(f"{REPO}/src/.config/roles.json"))
pals   = json.load(open(f"{REPO}/src/.config/palettes.json"))

def run_palette(theme, flavor):
    env = {**os.environ, "SHOW_COLORS_THEMES_DIR": LAZY}
    r = subprocess.run(["python3", script, "palette", theme, flavor],
                       env=env, capture_output=True, text=True)
    return {p.split()[0]: p.split()[1]
            for p in r.stdout.splitlines()
            if len(p.split()) == 2 and p.split()[1].startswith("#")}

def needed_names(roles_def):
    names = set(roles_def.get("SEG", []))
    for k in ("FG","OK","ERR","WARN","BG","TEXT"):
        if roles_def.get(k): names.add(roles_def[k])
    for k, v in roles_def.items():
        if (k.startswith("DC_") or k.startswith("GC_")) and v:
            names.add(v)
    return names

ok = fail = 0
for theme in sorted(roles):
    if theme.startswith("_"): continue
    t = roles[theme]
    for flavor in sorted(k for k in pals.get(theme,{}) if not k.startswith("_")):
        fdata = t.get(flavor, {})
        roles_def = fdata.get("_roles") or t.get("_roles", {})
        missing = needed_names(roles_def) - set(run_palette(theme, flavor))
        if missing:
            print(f"FAIL  {theme}/{flavor}: missing {sorted(missing)}")
            fail += 1
        else:
            ok += 1

print(f"\n{'ALL OK' if not fail else 'FAILURES FOUND'}: {ok} ok, {fail} failed")
PYEOF
```

**What a FAIL means:** a color name in `roles.json` doesn't appear in the extracted palette. Fix by:
1. Running `python3 src/get-colors.py --palette --theme <theme> --flavor <flavor>` to see what names are actually available
2. Updating the role name in `roles.json` to match
3. Re-running `python3 src/get-colors.py --export` then re-verifying

Users get the update on their next `sudo init-dotfiles.sh install user <name>` or `git pull` + redeploy.

---

## Adding a new theme — step by step

After following this guide, `set-theme --theme mytheme` will update the Starship prompt, `ls` colors, `git diff`/`git status` colors, and Neovim — all at once.

### 1. Install the Neovim plugin

Add the plugin to `src/.config/nvim/init.lua` in the theme plugins block (search for `lazy = false`):

```lua
{
    "author/mytheme.nvim",
    lazy = false,
    priority = 1000,
    config = function()
        if vim.g.active_theme == "mytheme" then
            require("mytheme").setup({ style = vim.g.mytheme_style })
            vim.cmd("colorscheme mytheme")
        end
    end,
},
```

The `vim.g.active_theme` guard ensures only the active theme runs its `colorscheme` call — all others load silently. Then install:

```bash
nvim --headless "+Lazy! sync" +qa
```

### 2. Inspect the palette

```bash
# Visual swatch — see all colors at a glance
python3 src/get-colors.py --show --theme mytheme --flavor dark

# Raw name/hex pairs — the exact names you will use in roles.json
python3 src/get-colors.py --palette --theme mytheme --flavor dark
```

**Before guessing role assignments from key names, get an objective ranking.** Add a minimal stub to `roles.json` — just `_nvim` metadata and one empty flavor entry, no `_roles` yet:

```json
"mytheme": {
    "_nvim": { "theme": "mytheme", "variant_key": "mytheme_style" },
    "dark": {}
}
```

Then run `--export` and open `COLORS.md`'s `mytheme` → **Accent Ranking** section:

```bash
python3 src/get-colors.py --export
```

This loads the real theme in headless Neovim and ranks every extracted color by how much the theme *actually* uses it (see [Accent Ranking — objective per-color usage](#accent-ranking--objective-per-color-usage) for the full mechanism). It works with zero `_roles` authored — this is the starting point, not something you do after guessing. Read the ranked list top-to-bottom: the highest-ranked colors are what the theme itself leans on most (good `SEG0`–`SEG5`/`OK`/`ERR`/`WARN` candidates, matched by hue to the role you need); the lowest-ranked, least-saturated color is your `SEG6` candidate — every existing theme puts a muted/neutral color there rather than a 7th vivid accent (see [When hex differences are enough](#when-hex-differences-are-enough)).

Use the mapping table below as a **secondary aid** — once Accent Ranking has told you *which* colors matter, this table helps you match ranked candidates to *which* semantic role they fit by typical key-name conventions:

| Role(s) | What to pick | Typical key names |
|---------|-------------|-------------------|
| `BG` | Editor background — nvim `Normal` bg. The one color that makes a flavor instantly recognizable. | `bg`, `base`, `background`, `uibackground` |
| `TEXT` | Editor body text — nvim `Normal` fg. Must contrast with `BG`. | `fg`, `text`, `default`, `fujiWhite` |
| `FG` | Text on accent pills (SEG1–SEG6). Use a near-black/near-white, often the same key as `BG`. | same as `BG`, or a near-black/paper-white |
| `SEG` (×7) | 7 accent colors for segment backgrounds, left→right — `SEG0`-`SEG5` vibrant, `SEG6` muted/neutral (see [Color roles reference](#color-roles-reference)). | any 7 distinct accents, last one muted |
| `OK`, `GC_ADDED`, `GC_NEW`, `DC_EXEC`, `DC_SOURCE` | Green-ish | `green`, `success`, `bright_green` |
| `ERR`, `GC_UNTRACKED`, `GC_OLD` | Red-ish | `red`, `danger`, `bright_red` |
| `WARN`, `GC_CHANGED`, `GC_ARCHIVE` | Orange or warm yellow | `orange`, `warning`, `bright_orange` |
| `GC_META`, `GC_TAG`, `DC_TEXT` | Yellow or secondary accent | `yellow`, `bright_yellow` |
| `GC_FRAG`, `DC_LINK`, `DC_MEDIA` | Purple or violet | `purple`, `mauve`, `violet` |
| `GC_BRANCH`, `DC_DIR` | Cyan or blue | `cyan`, `teal`, `sapphire`, `blue` |
| `GC_REMOTE`, `GC_CHANGED`, `DC_ARCHIVE` | Orange | `orange`, `peach` |
| `DC_IMAGE` | Pink or red | `pink`, `red`, `maroon` |
| `DC_DOC` | Blue or sky | `blue`, `sky`, `sapphire` |
| `DC_DIMMED` | Muted gray or overlay | `gray`, `overlay0`, `fujiGray` |

> **Bearded:** 60+ flavors but consistent names across all of them (`red`, `orange`, `purple`, `green`, `blue`, `turquoize`, `primary`, `success`, `danger`, `warning`, `border`, `pink`, `yellow`). One shared `_roles` covers all 60+ flavors.

> **Kanagawa:** wave/dragon/lotus use different name conventions because the extractor strips flavor prefixes. Run `--palette kanagawa wave`, `--palette kanagawa dragon`, `--palette kanagawa lotus` separately and use the stripped names you see in each output.

**If the theme's palette isn't a static Lua table** (e.g. it's built by a function that conditionally assigns fields based on `vim.o.background` or a config flag — `ayu` does this, see `Shatur/neovim-ayu`'s `colors.lua`), the generic regex-based extractors in `get-colors.py` won't parse it. Write a dedicated `_extract_<theme>_flavor(themes_dir, flavor)` function instead — `_extract_ayu_flavor` is the reference example: it locates each flavor's branch by known indentation/anchor text and regexes `name = 'hex'` pairs out of just that branch, plus any static colors declared outside the function (shared across all flavors). Wire it into `extract_palette()`'s per-theme dispatch and add the theme/flavor list to `cmd_export`'s `all_themes` dict. This follows the same one-extractor-per-nonstandard-theme pattern already used for `oasis`, `bamboo`, `tokyonight`, `flexoki`, `onedarkpro`, and `bearded` — add unit tests for it.

**Registration checklist — every new theme needs all of these, not just the extractor.** It's easy to wire the extractor and `cmd_export`'s `all_themes` dict (both needed to make `--export` work) and stop there, but `--show`/`--palette`/`--matrix` need two more registration points or they'll error/no-op on the new theme:

- `KNOWN_THEMES` (module-level list near the top of `get-colors.py`)
- `show_theme()`'s `if theme == ... elif theme == ...` dispatch
- `extract_palette()`'s per-theme dispatch
- `cmd_export`'s `all_themes` dict

### 2.5. Generate PICK-ROLES.md instead of hand-picking roles

**This replaces guessing role assignments yourself.** Once step 2's `--export` has given you Accent Ranking data for the new theme (with a `_roles`-less stub in `roles.json`), generate a **`PICK-ROLES.md`** at the repo root — a per-flavor pick table for a human to review and edit, instead of an agent/author silently choosing every role mapping. This file is meant to be committed.

**Structure**, one section per flavor (with a `## Contents` TOC linking to each):

| Column | What it shows |
|---|---|
| Element | The role key (`BG`, `TEXT`, `FG`, `SEG0`–`SEG6`, `OK`, `ERR`, `WARN`, every `DC_*`/`GC_*`) |
| Available Colors | Up to 5 ranked candidates (Accent Ranking order) filtered to the hue family that role expects — see below |
| Recommended | The top-ranked candidate — same filtering, just the first pick |
| Already Recommended In | Every *other* Element (same flavor) whose Recommended is the identical color name — informational, not a conflict (per [Color selection philosophy](#color-selection-philosophy), sharing a name across roles is normal) |
| Pick | Defaults to Recommended; the human edits this to any other candidate (or any other palette color) before it's applied |

Each color cell shows `name` `` `#hexvalue` `` on one line, the swatch image centered underneath.

**Hue filtering:**

- `SEG0`–`SEG6` follow a fixed, strict per-slot hue bucket: `SEG0` reds, `SEG1` oranges, `SEG2` purples, `SEG3` greens, `SEG4` cyans/blues, `SEG5` yellows (oranges also allowed — few themes have a color that reads as pure yellow), `SEG6` muted (low-saturation or near-black/near-white).
- Every other role uses the categories from the mapping table in step 2 above (e.g. `ERR`/`GC_UNTRACKED`/`GC_OLD` → red-ish, `DC_DIMMED` → muted).
- Classify each candidate's hue via HSL (`colorsys.rgb_to_hls`); bucket boundaries: red `<15°or≥345°`, orange `<45°`, yellow `<70°`, green `<160°`, cyan `<200°`, blue `<255°`, purple `<300°`, else pink. "Muted" overrides hue entirely: saturation `<20%`, or lightness `>85%`/`<12%`.
- Exclude the color names already assigned to `BG`/`TEXT`/`FG` from every `SEG`/other candidate pool — otherwise a structural editor color (background/foreground) can get recommended as an accent by mistake.
- Roles other than `OK`/`ERR`/`WARN` also exclude the 7 colors already recommended for `SEG0`–`SEG6` from their candidate pool — a `DC_*`/`GC_*` role gets its own identity instead of silently doubling up with whatever a segment already claimed. `OK`/`ERR`/`WARN` are the exception (they're *expected* to match a `SEG` color — e.g. `ERR` and `SEG0` sharing the same red is the norm, per [Color roles reference](#color-roles-reference)). If excluding `SEG` colors leaves a role with zero candidates in its hue family, fall back to allowing them rather than recommending an empty/off-hue pick.

Once the human has filled in every `Pick` column, apply those values as the `_roles` mapping in step 3 below (shared or per-flavor, per that step's decision table) — `PICK-ROLES.md`'s `Pick` column *is* the role mapping, just staged for review before it's committed to `roles.json`.

### 3. Add the role mapping to roles.json

**First, decide: shared `_roles` or per-flavor?**

| Situation | Use |
|-----------|-----|
| Flavors have genuinely distinct accent hex values (monokai, bearded) | Shared `_roles` at theme level — `BG` carries the identity automatically |
| Flavors share all accent hex values (tokyonight night/storm) | Per-flavor — choose *different color names* to force visible distinction |
| Flavors have subtly similar accents (catppuccin dark flavors) | Per-flavor — anchor each flavor to a different color family |
| Theme has a dark + light split | Per-flavor — `BG`/`TEXT` keys differ and must be specified separately |

**Shared `_roles` (single flavor or flavor-invariant accents):**

```json
"mytheme": {
    "_default_flavor": "dark",
    "_delta": { "syntax_theme": "Mytheme Dark" },
    "_nvim": { "theme": "mytheme", "variant_key": "mytheme_style" },
    "_roles": {
        "BG":   "bg_editor",
        "TEXT": "fg_editor",
        "SEG": ["accent_red", "accent_orange", "accent_yellow", "accent_green", "accent_cyan", "accent_purple", "muted_gray"],
        "FG": "bg_editor",
        "OK": "accent_green",   "ERR": "accent_red",    "WARN": "accent_yellow",
        "DC_DIR":     "accent_cyan",    "DC_LINK":    "accent_purple",
        "DC_EXEC":    "accent_green",   "DC_SOURCE":  "accent_green",
        "DC_TEXT":    "accent_yellow",  "DC_IMAGE":   "accent_red",
        "DC_MEDIA":   "accent_purple",  "DC_ARCHIVE": "accent_orange",
        "DC_DOC":     "accent_cyan",    "DC_DIMMED":  "muted_gray",
        "GC_ADDED":     "accent_green",   "GC_CHANGED":   "accent_orange",
        "GC_UNTRACKED": "accent_red",     "GC_BRANCH":    "accent_cyan",
        "GC_REMOTE":    "accent_orange",  "GC_TAG":       "accent_yellow",
        "GC_OLD":       "accent_red",     "GC_NEW":       "accent_green",
        "GC_META":      "accent_yellow",  "GC_FRAG":      "accent_purple"
    }
}
```

**Per-flavor `_roles` (flavor-specific accent name choices):**

```json
"mytheme": {
    "_default_flavor": "dark",
    "_nvim": { "theme": "mytheme", "variant_key": "mytheme_style" },
    "dark": {
        "_delta": { "syntax_theme": "Mytheme Dark" },
        "_roles": {
            "BG": "bg_dark", "TEXT": "fg_dark", "FG": "bg_dark",
            "SEG": ["dark_red", "dark_orange", "dark_yellow", "dark_green", "dark_cyan", "dark_purple", "dark_gray"],
            "DC_DIR": "dark_cyan",  "GC_BRANCH": "dark_cyan",
            "GC_FRAG": "dark_purple", "DC_LINK": "dark_purple",
            ...
        }
    },
    "light": {
        "_delta": { "syntax_theme": "Mytheme Light" },
        "_roles": {
            "BG": "bg_light", "TEXT": "fg_light", "FG": "bg_light",
            "SEG": ["light_red", "light_orange", "light_yellow", "light_green", "light_teal", "light_mauve", "light_gray"],
            "DC_DIR": "light_teal", "GC_BRANCH": "light_teal",
            ...
        }
    }
}
```

**`_nvim` fields:**

| Field | What to put |
|-------|-------------|
| `_nvim.theme` | The `vim.g.active_theme` value written to `theme.lua` — matches the `if` guard in `init.lua` |
| `_nvim.variant_key` | The `vim.g.<key>` variable written for the flavor — matches what `init.lua` reads (e.g. `mytheme_style`) |
| `_delta.syntax_theme` | Official built-in `bat`/`delta` theme name (e.g. `Catppuccin Mocha`, `gruvbox-dark`, `Monokai Extended`); leave unset or `""` for themes not bundled in `bat`/`delta` so both `bat` and `git-delta` use our generated `dotfiles-<theme>-<flavor>.tmTheme` |

**`init.lua` block** — add a guarded config entry to `src/.config/nvim/init.lua` alongside the other theme plugins:

```lua
{
    "author/mytheme.nvim",
    lazy = false, priority = 995,
    config = function()
        if vim.g.active_theme == "mytheme" then
            require("mytheme").setup({ style = vim.g.mytheme_style or "dark" })
            vim.cmd.colorscheme("mytheme-" .. (vim.g.mytheme_style or "dark"))
        end
    end,
},
```

### 4. Regenerate palettes.json

```bash
# Sync plugins first if you just added one
nvim --headless "+Lazy! sync" +qa

# Regenerate — writes to src/.config/palettes.json automatically
python3 src/get-colors.py --export
```

If `--export` prints a warning that some of your new theme's flavors duplicate an earlier flavor's `SEG0`, either accept that (those flavors will render identically to the one they duplicate, except for the `BG`/`TEXT` pill), re-run with `--blend` to auto-differentiate them, or hand-author per-flavor `_roles` with different color name choices per [Color selection philosophy](#color-selection-philosophy).

Verify the entry is present:

```bash
python3 -c "
import json
d = json.load(open('src/.config/palettes.json'))
print(list(d['mytheme'].keys()))
"
```

Expected: your flavor names plus `_default_flavor`, `_nvim`, `_delta`, `_roles`.

### 5. Deploy and test

```bash
# Deploy to the active shell
cp src/.config/roles.json    ~/.config/roles.json
cp src/.config/palettes.json ~/.config/palettes.json
source ~/.bashrc

# Apply the theme — all outputs rendered in one call
set-theme --theme mytheme
set-theme --theme mytheme --flavor dark
```

**Verify starship** — prompt updates immediately; confirm no unreplaced placeholders:

```bash
grep "color_seg" ~/.config/starship.toml    # should show hex values, not {{...}}
```

**Verify dircolors** — `ls` colors update immediately:

```bash
mkdir /tmp/dc_test && cd /tmp/dc_test
touch file.py file.go file.md image.png archive.zip doc.pdf build.pyc
chmod +x file.py
ls --color=always -la
cd - && rm -rf /tmp/dc_test
```

**Verify git colors** — in any git repo:

```bash
git status                                  # colored added/modified/untracked
git diff                                    # colored diff with hunk highlighting (delta)
git log --oneline --graph --decorate -10    # colored branch/tag/remote decorations
git config --list | grep "^color\."         # all values should be hex, not empty
```

**Verify lazygit, yazi, bat & eza** — all four update automatically with zero extra theme config:

```bash
grep "{{" ~/.config/lazygit/config.yml ~/.config/yazi/theme.toml ~/.config/eza/theme.yml  # expect no output
cat ~/.config/bat/config ~/.config/yazi/bat-theme.lua   # built-in theme (Catppuccin/Gruvbox/Monokai) or dotfiles-<theme>-<flavor>
ll                                                      # check themed eza icons + git status
lg                                                      # check themed borders + delta diffs
ly                                                      # check 1-line Starship header, themed UI, bat.yazi & whatchanged.yazi
```

### 6. Commit

**Add the theme to `README.md`'s Credits section** (`## Credits` → `**Themes**` line) before committing — a link to the theme's own plugin repo, inserted alphabetically alongside the existing entries.

```bash
git add src/.config/nvim/init.lua
git add src/.config/roles.json
git add src/.config/palettes.json
git add README.md
git commit -m "feat: add mytheme theme"
```

### 7. Commit everything

```bash
git add src/.config/nvim/init.lua
git add src/.config/roles.json
git add src/.config/palettes.json
git commit -m "feat: add mytheme theme"
```

---

## Testing a theme

Use `preview-themes.py` to see all outputs at once without switching your active theme:

```bash
# Preview a single flavor — all outputs (dircolors, git status, git diff, prompt, nvim)
python3 src/preview-themes.py --theme mytheme --flavor dark --include-nvim
```

Or test each output manually:

### Dircolors test

```bash
mkdir /tmp/dc_test && cd /tmp/dc_test

# Create one file of each major category
touch main.py main.go main.rs main.ts            # source
touch README.md config.yaml .env Makefile        # text/config
touch photo.png screenshot.jpg icon.svg          # images
touch song.mp3 video.mp4 clip.mkv               # media
touch backup.zip archive.tar.gz package.deb     # archives
touch report.pdf slides.pptx spreadsheet.xlsx   # documents
touch debug.log build.pyc .cache                 # dimmed
chmod +x main.py                                 # executable

ls --color=always -la

cd - && rm -rf /tmp/dc_test
```

### Git colors test

In any git repo with changes:

```bash
# Status colors
git status

# Diff colors (added=green, removed=red, header=yellow, hunk=purple)
git diff

# Log decoration colors (branch=cyan, tag=yellow, remote=orange)
git log --oneline --graph --decorate -10

# Verify the underlying config
git config --list --show-origin | grep "^file.*color"
```

---

## preview-themes.py reference

Renders every theme/flavor to a set of temp files and shows the live output in the terminal. Useful for comparing themes side-by-side before committing to one.

```bash
# Default — shows dircolors (ls), git status, git diff (delta), starship prompt
python3 src/preview-themes.py
python3 src/preview-themes.py --theme catppuccin
python3 src/preview-themes.py --theme gruvbox --flavor light
python3 src/preview-themes.py --theme gruvbox --flavor light --starship-template powerline

# Restrict to one or more outputs
python3 src/preview-themes.py --prompt
python3 src/preview-themes.py --git-diff
python3 src/preview-themes.py --git-status
python3 src/preview-themes.py --dir-colors
python3 src/preview-themes.py --prompt --git-diff

# Add nvim preview to the loop — opt-in, launches nvim per combo
python3 src/preview-themes.py --include-nvim
python3 src/preview-themes.py --theme gruvbox --flavor light --include-nvim
python3 src/preview-themes.py --theme monokai --flavor machine --include-nvim
python3 src/preview-themes.py --theme catppuccin --flavor mocha --include-nvim --prompt

# --prompt without --starship-template cycles ALL available templates
python3 src/preview-themes.py --theme gruvbox --flavor dark --prompt
# --prompt with --starship-template shows only that template
python3 src/preview-themes.py --prompt --starship-template pills
```

**Output flags:**

| Flag | What it shows | On by default? |
|------|--------------|----------------|
| `--dir-colors` | `eza -la` listing with theme `eza` + dircolors applied (fallback: `ls -lhA`) | Yes |
| `--git-status` | Sample git repo: staged / unstaged / untracked files | Yes |
| `--git-diff` | Sample Python diff rendered by delta with theme colors | Yes |
| `--prompt` | Starship prompt rendered via PTY (or subprocess fallback) | Yes |
| `--nvim` | Sample Python file with treesitter syntax highlighting — **selective** | **No — opt-in only** |
| `--include-nvim` | Same nvim preview — **additive** (adds nvim to whatever is shown, including defaults) | **No — opt-in only** |

Both flags are opt-in because they spawn one `nvim --headless` process per combo (~2–3 s each). Use `--theme` + `--flavor` to keep it fast.

```bash
# nvim only
preview-themes.py --nvim --theme gruvbox --flavor light

# full default set + nvim
preview-themes.py --include-nvim --theme gruvbox --flavor light

# nvim + prompt only
preview-themes.py --nvim --prompt --theme gruvbox --flavor light
```

**How the nvim preview works:**
1. A temp `XDG_CONFIG_HOME/nvim/theme.lua` is written with the target colorscheme and flavor
2. The installed `~/.config/nvim/init.lua` is copied into the same temp dir (so `stdpath("config")` resolves there without touching the live config)
3. `nvim --headless sample.py -c "luafile capture.lua"` is run — the embedded Lua script uses `query:iter_captures` from the treesitter highlight query to collect per-span colors, then writes ANSI-escaped output to a temp file
4. The ANSI output is printed; each line is padded to full terminal width with the theme background using `\e[K`

Requires: nvim installed, dotfiles installed (`~/.config/nvim/init.lua` present), treesitter parser for `python` compiled.

---

## get-colors.py reference

`src/get-colors.py` reads palette data directly from installed Neovim lazy plugins (`~/.local/share/nvim/lazy/` by default). Override with `--themes-dir PATH` or `SHOW_COLORS_THEMES_DIR=/path/to/lazy`.

### When to run what

| Command | When to run | What it does |
|---|---|---|
| `python3 src/get-colors.py --show [--theme T] [--flavor F]` | Browsing or adding a theme | Prints live ANSI color swatches for raw plugin palette entries |
| `python3 src/get-colors.py --palette --theme T --flavor F` | Checking exact token names for `roles.json` | Prints `name #hex` pairs for scripting or verification |
| `python3 src/get-colors.py --matrix [--prompt \| --colors] [--theme T]` | Auditing role assignments across flavors (no plugins needed) | Prints resolved `SEG*` / `DC_*` / `GC_*` colors from committed `palettes.json` |
| `python3 src/get-colors.py --export` | Inspecting raw plugin palettes without modifying duplicate flavors | Regenerates `palettes.json`, `COLORS.md`, and `.assets/swatches/*.png` (warns on duplicate accents) |
| `python3 src/get-colors.py --export --blend` | **Standard export before committing** after editing `roles.json` or updating plugins | Regenerates `palettes.json`, `COLORS.md`, and `.assets/swatches/*.png`, plus inversely reshades duplicate-accent flavors by `BG` lightness with WCAG contrast clamping |

```bash
# Visual display — live ANSI swatches, one color block per palette entry
python3 src/get-colors.py --show                                        # all themes
python3 src/get-colors.py --show --theme catppuccin                      # one theme, all flavors
python3 src/get-colors.py --show --theme catppuccin --flavor mocha       # one specific flavor
python3 src/get-colors.py --show --theme bearded --flavor milkshake-raspberry

# Role matrix — unified table: all themes × all flavors as rows, roles as columns.
# Each cell shows a live 24-bit ANSI swatch (██) painted on the flavor's own BG + hex value.
# Reads from palettes.json — no plugins needed.
python3 src/get-colors.py --matrix --prompt | less -R                              # all themes, prompt roles
python3 src/get-colors.py --matrix --colors | less -R                              # all themes, DC_* / GC_*
python3 src/get-colors.py --matrix          | less -R                              # all themes, all roles
python3 src/get-colors.py --matrix --theme catppuccin                              # one theme, all flavors
python3 src/get-colors.py --matrix --theme catppuccin --flavor mocha               # single flavor
python3 src/get-colors.py --matrix --theme catppuccin --flavor mocha --prompt      # single flavor, prompt only

# Automated audit — checks unresolved roles, SEG drift, duplicate SEG0, blend hue drift (>5°),
# and WCAG 2.1 foreground-vs-BG contrast across all flavors. Exits non-zero on hard failures.
python3 src/get-colors.py --audit                                                  # all themes
python3 src/get-colors.py --audit --theme ayu                                      # one theme

# Visual swatch diff — same columns as --matrix, no hex text, changed cells as ██|██ on flavor BG,
# unchanged cells as ·, and unchanged flavors omitted. Compares against HEAD by default.
python3 src/get-colors.py --diff                                                   # working tree vs HEAD
python3 src/get-colors.py --diff --colors --theme gruvbox                          # DC_*/GC_* for gruvbox
python3 src/get-colors.py --diff --base HEAD~1                                     # compare against git ref
python3 src/get-colors.py --diff --base /tmp/old-palettes.json                     # compare against a file

# Scripting: output "name hex" pairs (one per line)
python3 src/get-colors.py --palette --theme monokai --flavor spectrum
python3 src/get-colors.py --palette --theme kanagawa --flavor dragon
python3 src/get-colors.py --palette --theme gruvbox --flavor dark

# Generate/refresh palettes.json + COLORS.md + swatches from installed plugins
python3 src/get-colors.py --export                                      # raw export (warns on duplicate accents)
python3 src/get-colors.py --export --blend                              # standard export with WCAG-clamped accent blend
python3 src/get-colors.py --export --output /tmp/palettes-preview.json
```

**`--matrix`** reads `palettes.json` and prints one continuous table across all flavors — no Neovim plugins needed. Each row is `theme/flavor`, each column is a role, and each `██` swatch is framed on that flavor's own `BG` so you can judge contrast against both dark and light backgrounds. Two submodes keep the output scannable:

| Flag | Columns | Use for |
|---------|---------|---------|
| `--matrix --prompt` | SEG0–SEG6, BG, TEXT, FG, OK, ERR, WARN | Checking prompt color identity per flavor |
| `--matrix --colors` | DC_DIR…DC_DIMMED + GC_ADDED…GC_FRAG | Checking ls + git color assignments |
| `--matrix` (no flags) | All of the above | Full overview |
| `--matrix --theme NAME` | same as above, filtered | One theme, all its flavors |
| `--matrix --theme NAME --flavor NAME` | same as above, filtered | Single flavor only |

**`--audit`** runs five automated checks against `palettes.json` (no Neovim plugins needed) and exits `1` if any hard invariant fails:
1. **Unresolved / invalid roles** — every `PROMPT`, `DC_*`, and `GC_*` role resolves to a valid `#rrggbb`.
2. **SEG slot drift** — sibling flavors of a theme keep matching `SEG` slot order.
3. **Duplicate `SEG0` flavors** — warns if sibling flavors still share identical `SEG0` hex (run `--export --blend`).
4. **Blend hue drift** — every `*__blend` entry stays within `±5°` HLS hue of its original color.
5. **WCAG 2.1 contrast vs `BG`** — checks `TEXT`/`OK`/`ERR`/`WARN`/`DC_*`/`GC_*` against `BG` (fails `< 3.0:1`, or `< 2.0:1` for `DC_DIMMED`; warns `< 4.5:1`, or `< 3.0:1` for `DC_DIMMED`).

**`--diff`** compares a baseline (`--base REF_OR_PATH`, default `HEAD`) against the current `palettes.json` using the exact same columns as `--matrix`, hiding hex text so only changed cells stand out (`██|██` on the flavor's `BG`) while unchanged cells show `·` and completely unchanged flavors are omitted. Supports `--prompt`, `--colors`, `--theme`, and `--flavor`.

**`--export` (`--blend`)**:
1. Locates `roles.json` (sibling `.config/` → `~/.config/roles.json`)
2. Calls `palette <theme> <flavor>` for every known flavor
3. Merges palette hex values with the existing `_roles`/`_nvim` structure (and with `--blend`, reshades duplicate-accent flavors inversely by `BG` lightness)
4. Writes `palettes.json` next to `roles.json` (or `--output`), plus `src/COLORS.md` (with Accent Ranking via headless Neovim) and `src/.assets/swatches/*.png`

### When to run what

| Goal | Command | Needs plugins |
|------|---------|---------------|
| Browse raw Neovim plugin colors for a theme | `python3 src/get-colors.py --show --theme NAME` | Yes |
| Dump `name hex` pairs for scripting | `python3 src/get-colors.py --palette --theme T --flavor F` | Yes |
| Inspect resolved roles across all flavors on their real `BG` | `python3 src/get-colors.py --matrix [--prompt\|--colors]` | No |
| Verify no regressions (missing roles, hue drift, WCAG contrast) | `python3 src/get-colors.py --audit [--theme NAME]` | No |
| Visually review only what changed after editing `roles.json` or blend math | `python3 src/get-colors.py --diff [--base REF\|FILE]` | No |
| Re-export `palettes.json` + `COLORS.md` + swatches after edits or plugin updates | `python3 src/get-colors.py --export --blend` | Yes |
