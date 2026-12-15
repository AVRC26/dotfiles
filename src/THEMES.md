# Theme System — Gogh + 16-Color ANSI

Every tool in this repo uses **static 16-color ANSI configs** driven live by **[Gogh](https://github.com/Gogh-Co/Gogh)** (1,279 community terminal color schemes) via **OSC 4/10/11/12**.

- **Zero Python at runtime:** `set-theme` / `get-theme` are pure Bash (Linux/WSL/Git Bash) and pure PowerShell (Windows).
- **Zero vendored theme data:** `~/.config/gogh-themes.tsv` is fetched directly from upstream Gogh (`data/themes.json`) on install and refreshed anytime with `set-theme --update`.
- **100% untouched Gogh colors:** Exact upstream `background`, `foreground`, `cursor`, and `color_01`–`color_16` values are emitted verbatim with zero color math.
- **Instant live sync across all open shells:** Changing themes takes `< 5 ms`, writes `~/.config/osc-palette.sh`, and every open shell picks it up automatically on the next prompt via `_dotfiles_sync_theme`. Even already-open Neovim windows repaint live.

---

## Quick Usage

### Linux / WSL / Git Bash
```bash
set-theme --theme "Monokai Pro"                 # exact name or slug (monokai-pro)
set-theme --theme "Catppuccin Mocha"
set-theme --theme "Gruvbox Light"
set-theme --search gruvbox                      # live 16-color swatch search
set-theme --list --variant dark                 # browse dark schemes
set-theme --random --variant light              # apply a random light scheme
set-theme --starship-template sanmue            # switch Starship prompt layout (or -T -p to preview all 8)
set-theme --preview                             # headless preview of all tools (+ optional ly/lg prompt)
set-theme --theme "Catppuccin Latte" --preview  # switch and preview in one command
set-theme --update                              # refresh ~/.config/gogh-themes.tsv from Gogh
get-theme                                       # show active theme, variant, and template
```

### Windows PowerShell
```powershell
Set-Theme -Theme "Catppuccin Macchiato"
Set-Theme -Search catppuccin -Variant light
Set-Theme -Random -Variant dark
Set-Theme -StarshipTemplate pills
Set-Theme -Update
Get-Theme
```

---

## Defaults

| Environment / Role | Default Gogh Theme | Default Starship Template |
|---|---|---|
| Linux / WSL user | `Monokai Pro` | `moir` |
| Linux / WSL root | `Gruvbox Light` | `sanmue` |
| Windows | `Catppuccin Macchiato` | `pills` |

---

## How It Works

```text
Upstream Gogh data/themes.json
   │  (fetched at install or via set-theme --update; parsed by pure awk / PowerShell)
   ▼
~/.config/gogh-themes.tsv  (1,279 lines: name|variant|bg|fg|cursor|c0..c15)
   │  (read offline in < 5 ms by set-theme)
   ▼
~/.config/osc-palette.sh   (OSC 4/10/11/12 + export DOTFILES_THEME_VARIANT=dark|light)
   │  (sourced on startup, set-theme, and cross-terminal PROMPT_COMMAND mtime hook)
   ▼
Terminal Palette (Termius, Alacritty, WezTerm, Kitty, Ghostty, Windows Terminal, iTerm2)
   │
   ▼
Static 16-Color ANSI Configs:
  Starship · Neovim (colors/ansi.lua) · bat & git-delta (bat-ansi.tmTheme)
  Lazygit · Yazi · eza · dircolors · fzf (--color=16)
```

### ANSI Slot Contract (shared across all tools)

| ANSI Slot | Gogh Key | Role |
|---|---|---|
| `default` / `NONE` | `foreground` / `background` | Bare-canvas text (`nerd-font` user/host, Neovim `Normal`, `eza`/`yazi`/`lazygit` default text) — guaranteed contrast on both dark and light schemes |
| `0` (`black`) | `color_01` | Pill background (`sanmue`, user/host pill as `bg:black fg:white`), dark text on colored Starship pills (`fg:black`), Neovim `CursorLine` / `Pmenu` |
| `1` (`red`) | `color_02` | Errors, `ERR`, deleted/archive/old diff, Starship `SEG0` |
| `2` (`green`) | `color_03` | Success, `OK`, executables, strings, added/new diff, Starship `SEG3` |
| `3` (`yellow`) | `color_04` | Warnings, `WARN`, source/numbers, modified/changed, Starship `SEG1` |
| `4` (`blue`) | `color_05` | Directories, functions, branches, Starship `SEG5` |
| `5` (`magenta`/`purple`) | `color_06` | Keywords, images, tags, Starship `SEG2` |
| `6` (`cyan`) | `color_07` | Symlinks, operators, remote/tools, Starship `SEG4` |
| `7` (`white`) | `color_08` | Text inside `bg:black` pills (`bg:black fg:white`) |
| `8` (`bright-black`) | `color_09` | Comments (italic in Neovim), dimmed files (`.log`/`.pyc`), line numbers, Starship `SEG6`, inactive borders |
| `9`–`15` (`bright-*`) | `color_10`–`color_16` | Bright accents in Neovim Treesitter & `bat` (`@boolean`/`@constant`, `@type`, `@function.method`, `@property`/`@attribute`, `@variable.parameter`, `@string.escape`) |

> **Light themes & `DOTFILES_THEME_VARIANT`:** `osc-palette.sh` exports `DOTFILES_THEME_VARIANT="dark"` or `"light"` from Gogh's `variant` column, which Neovim reads to set `vim.o.background` (and `lualine` / Yazi `Status:style()` use to pick ANSI 15 vs ANSI 0 text on colored mode pills). For Starship pills, `bg:black fg:white` stays readable across both inverted (`Gruvbox Light`) and non-inverted (`Catppuccin Latte`, `Ayu Light`) light schemes; if you prefer a guaranteed inverted pill box even where `color_01 == background`, Starship supports `reversed` as a one-line swap.
>
> **Upstream Gogh palette quality:** Because `set-theme` emits every Gogh palette 100% untouched without color filtering or calculations, a small subset of community-submitted Gogh themes assign near-background colors to ANSI bright slots `8–15` (for example, `Minimal Kiwi Theme`), making comments, types, decorators, and parameters unreadable. If `set-theme --random` lands on one, re-run `set-theme --random` or pick a well-maintained scheme (`Catppuccin *`, `Monokai Pro`, `Gruvbox *`, `Tokyo Night`, `Dracula`, `Nord`, `One Dark`).

---

## Starship Prompt Templates

Eight static ANSI layouts live under `src/.config/starship/`:

`dracula` · `moir` · `nerd-font` · `pills` · `powerline` · `sanmue` · `seeker` · `sepan`

Switching with `set-theme --starship-template NAME` copies the template to `~/.config/starship.toml` (resolving `{{SEP_TRANS}}`) and derives the 1-line `~/.config/yazi/starship.toml` header (`add_newline = false`, `$fill` replaced with `" "`) in pure `awk`.
