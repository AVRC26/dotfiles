# Theme System — Gogh + 16-Color ANSI

Every tool in this repo uses **static 16-color ANSI configs** driven live by **[Gogh](https://github.com/Gogh-Co/Gogh)** via **OSC 4/10/11/12**.

## Design Invariants

- **Zero Python:** Runtime, preview, and tests (`src/tests/test_gogh_theme.sh`) are pure Bash + POSIX `awk` (Linux/WSL/Git Bash) and pure PowerShell (Windows).
- **Zero color calculations:** Exact upstream Gogh hex values (`background`, `foreground`, `cursor`, `color_01`–`color_16`) are emitted verbatim with no blending, luminance math, or contrast rewriting.
- **Zero vendored theme data:** `~/.config/gogh-themes.tsv` is fetched from upstream Gogh (`data/themes.json`) at install and refreshed via `set-theme --update`.
- **Single dark/light signal:** `DOTFILES_THEME_VARIANT=dark|light` (from Gogh's `variant` column) is the only dynamic branch; all tool configs map it strictly to static ANSI slots `0–15` or `default`/`NONE`.
- **Cross-terminal live sync:** `set-theme` writes `~/.config/osc-palette.sh` (`< 5 ms`); every open shell picks up changes on the next prompt via `_dotfiles_sync_theme` (`PROMPT_COMMAND` mtime hook), repainting even already-open Neovim windows.

---

## File Map

| Repo Path | Installed Path | Role |
|---|---|---|
| `src/.bashrc` | `~/.bashrc` | 13-line lazy loader for `set-theme`/`get-theme`, `_dotfiles_sync_theme` mtime hook, `_fix_prompt_streak` BCE fix, `FZF_DEFAULT_OPTS="--color=16"` |
| `src/theme.sh` | `~/.config/dotfiles-theme.sh` | Lazy-loaded `set-theme` / `get-theme` CLI, Gogh `curl`+`awk` updater, Starship template switcher + variant sync, `--help` classic swatch table |
| `src/preview-theme.sh` | `~/.config/dotfiles-preview-theme.sh` | Headless preview across all tools + `--starship-template` 8-template preview + pure-lookup ANSI→RGB scrollback filter + optional `y/N` `ly`/`lg` launcher |
| `src/.config/starship/*.toml` | `~/.config/starship/*.toml` | 8 static ANSI Starship templates (`[palettes.dark]` + `[palettes.light]` on pill layouts; bare canvas on `nerd-font`) |
| `src/.config/nvim/colors/ansi.lua` | `~/.config/nvim/colors/ansi.lua` | 16-color `cterm` colorscheme (`termguicolors = false`) for Treesitter, diagnostics, `diffview.nvim`, `gitsigns`, `Telescope`, `nvim-tree`, `lualine` |
| `src/.config/bat/themes/bat-ansi.tmTheme` | `~/.config/bat/themes/bat-ansi.tmTheme` | Static 16-color ANSI `.tmTheme` (built once via `bat cache --build`), shared by `bat`, `bat.yazi`, and `git-delta` |
| `src/.config/git/theme.conf` | `~/.config/git/theme.conf` | Static ANSI git colors + `[delta "theme-colors"]` (`syntax-theme = bat-ansi`, `reverse` emphasis) |
| `src/.config/yazi/theme.toml` + `init.lua` | `~/.config/yazi/` | Static ANSI Yazi theme + `Status:style()` light-mode pill contrast wrapper + `bat.yazi` wired to `bat-ansi` |
| `src/.config/eza/theme.yml` + `dircolors` | `~/.config/eza/theme.yml`, `~/.dircolors` | Static ANSI file/git/header colors |
| `src/.config/lazygit/config.yml` | `~/.config/lazygit/config.yml` | Static ANSI Lazygit UI + `delta` pager + `E` Diffview shortcut |
| `src/tests/test_gogh_theme.sh` | — | Pure-Bash test suite (shell syntax, static configs, Lua syntax, `set-theme`/`get-theme`/`--preview` E2E) |

---

## Quick Usage

### Linux / WSL / Git Bash
```bash
set-theme --help                                # usage + 8 classic theme families with 2-row 16-color + cursor swatches
set-theme --theme "Monokai Pro"                 # apply by exact name or slug (monokai-pro)
set-theme --search gruvbox                      # live 16-color swatch search
set-theme --list --variant dark                 # browse dark schemes
set-theme --random --variant light              # apply a random light scheme
set-theme --starship-template sanmue            # switch Starship layout (dracula|moir|nerd-font|pills|powerline|sanmue|seeker|sepan)
set-theme --preview                             # headless preview of active theme (+ single-key y/N for ly/lg)
set-theme -t "Catppuccin Latte" -p              # temporary preview (sticks in scrollback via RGB lookup; active theme unchanged)
set-theme -r -p                                 # temporary preview of a random theme
set-theme -T -p                                 # preview all 8 Starship templates on active theme (-t NAME -T -p for another theme)
set-theme -t "Paris" -p -x                      # preview/apply within-theme ANSI slot copies for broken Gogh themes (-x/--fix)
set-theme --update                              # refresh ~/.config/gogh-themes.tsv from upstream Gogh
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

### Defaults

| Environment / Role | Default Gogh Theme | Default Starship Template |
|---|---|---|
| Linux / WSL user | `Monokai Pro` | `moir` |
| Linux / WSL root | `Gruvbox Light` | `sanmue` |
| Windows | `Catppuccin Macchiato` | `pills` |

---

## Architecture & ANSI Slot Contract

```text
Upstream Gogh data/themes.json
   │  (fetched at install or via set-theme --update; parsed by pure awk / PowerShell)
   ▼
~/.config/gogh-themes.tsv  (pipe-delimited: name|variant|bg|fg|cursor|c0..c15)
   │  (read offline in < 5 ms by lazy-loaded ~/.config/dotfiles-theme.sh)
   ▼
~/.config/osc-palette.sh   (OSC 4/10/11/12 + export DOTFILES_THEME_VARIANT=dark|light)
   │  (sourced on startup, set-theme, and cross-terminal PROMPT_COMMAND mtime hook)
   ▼
Terminal Palette (Termius, Alacritty, WezTerm, Kitty, Ghostty, Windows Terminal, iTerm2)
   │
   ▼
Static 16-Color ANSI Configs (Starship · Neovim · bat & delta · Lazygit · Yazi · eza · dircolors · fzf)
```

| ANSI Slot | Gogh Key | Shared Role |
|---|---|---|
| `default` / `NONE` | `foreground` / `background` | Bare-canvas text (`nerd-font`, Neovim `Normal`, `eza`/`yazi`/`lazygit` default text) |
| `0` (`black`) | `color_01` | Pill surface (`color_surface`, dark `sanmue`), dark text on dark-theme colored pills, Neovim `CursorLine` (dark) / `Pmenu` |
| `1` (`red`) | `color_02` | Errors, `ERR`, deleted/archive/broken symlink, `@variable.builtin` (`self` italic), Starship `SEG0` |
| `2` (`green`) | `color_03` | Success, `OK`, executables, strings, added diff, Starship `SEG3` |
| `3` (`yellow`) | `color_04` | Warnings, `WARN`, source files, numbers, modified diff, Starship `SEG5` (cloud/infra) |
| `4` (`blue`) | `color_05` | Directories, functions, branches, Starship `SEG1` (directory/RAM — orange on Monokai Pro, blue elsewhere) |
| `5` (`magenta`/`purple`) | `color_06` | Keywords, word operators (`and`/`or`/`not`), images, tags, Starship `SEG2` |
| `6` (`cyan`) | `color_07` | Symlinks, symbol operators, f-string `{...}` braces, Starship `SEG4` |
| `7` (`white`) | `color_08` | Text on `bg:black` pills (`color_text`, lualine/Yazi status bar), light `sanmue` pill bg, dark `SEG6` |
| `8` (`bright-black`) | `color_09` | `# comments` & `"""docstrings"""` (italic), dimmed files (`.log`/`.pyc`), line numbers, borders |
| `9`–`15` (`bright-*`) | `color_10`–`color_16` | `9`: `@boolean`/`@constant`/`None`; `10`: `@string.escape`; `11`: `@type`/`@class`/`@module`; `12`: `@function.builtin`/`@function.method`; `13`: `@property`/`@attribute`/`@attribute.builtin`; `14`: `@variable.parameter`; `15`: light-mode pill text (`color_fg`, lualine, Yazi) |

---

## Per-Tool Wiring, Quirks & Fixes

### Starship (`src/.config/starship/*.toml` + `src/theme.sh`)
- **Dark/light palettes:** All 7 pill templates (`dracula`, `moir`, `pills`, `powerline`, `sanmue`, `seeker`, `sepan`) define `[palettes.dark]` and `[palettes.light]`. On light themes, ANSI `1–6` are dark saturated hues, so `[palettes.light]` flips pill text to `bright-white` (ANSI 15) and `color_seg6` to `black` (ANSI 0); `sanmue` flips `color_bg` `black`→`white` and `color_text` `white`→`black`; `dracula` and `seeker` also flip `color_bg` to `bright-white` (used as pill fg), and `dracula` `[username]` uses `color_surface` to match `[hostname]`.
- **Automatic variant sync:** `_dotfiles_sync_starship_variant()` updates `palette = 'dark'|'light'` in `~/.config/starship.toml` and `~/.config/yazi/starship.toml` whenever `[palettes.light]` is present.
- **Yazi 1-line header:** `_dotfiles_apply_starship_template()` derives `~/.config/yazi/starship.toml` (Row 2 only, `$fill` → `" "`, `add_newline = false`) in pure `awk`.
- **BCE scroll streak fix:** `_fix_prompt_streak` in `src/.bashrc` injects `\e[49m\e[K` **before** each `\n` in `PS1` (never after `\n`, which breaks readline cursor-width tracking). On Windows Terminal (`WT_SESSION`), `\e[?117h` disables BCE during prompt draw.
- **Non-interactive rendering:** `starship prompt` outside an interactive shell requires `STARSHIP_SHELL=sh` (otherwise bash `\[...\]` escapes print literally) and `--terminal-width="$PREVIEW_COLS"`.

### Neovim (`src/.config/nvim/init.lua` + `colors/ansi.lua`)
- **16-color `cterm` only:** `vim.opt.termguicolors = false`, `vim.o.background = vim.env.DOTFILES_THEME_VARIANT or "dark"`, and `colors/ansi.lua` uses strictly `ctermfg`/`ctermbg` `0–15` + `NONE` + `bold`/`italic`/`underline`/`reverse`.
- **Light-mode `CursorLine`:** `CursorLine` uses `underline = true` when `background == "light"` and `ctermbg = 0` when dark (avoids dark-on-dark highlight on light schemes).
- **`lualine.nvim`:** Uses an explicit 16-color `cterm` theme (`mode_fg = light ? 15 : 0`, `b`/`c` = `fg = 7, bg = 0`). Do **not** set `theme = "auto"` — under `termguicolors = false`, `auto` renders dark-on-dark and `NONE` inherits `StatusLine`'s `ctermbg = 0`.
- **Headless Treesitter preview (`preview-theme.sh`):** Must call `vim.treesitter.get_parser(buf, "python"):parse()` before `vim.inspect_pos()`, and walk `info.treesitter` backwards skipping empty captures like `@spell` (which otherwise mask `@comment` and `@string.documentation`).

### `bat` & `git-delta` (`bat-ansi.tmTheme` + `git/theme.conf`)
- **Sibling `syntect` tools:** `delta` does not invoke `bat`; both share `syntect` and read `~/.config/bat/themes/bat-ansi.tmTheme` (compiled once via `bat cache --build`).
- **ANSI sentinel hex:** `bat-ansi.tmTheme` uses `bat`/`syntect`'s special 8-digit RGBA sentinels (`#00000001` = terminal default fg; `#00000000`–`#0f000000` = ANSI `0–15`). Without the global `#00000001` foreground, plain identifiers fall back to grey (`38;5;8`).
- **~95% 1:1 with Neovim:** Scopes match `colors/ansi.lua` (`@boolean` = `9`, `@attribute.builtin` = `13`, `self` = `1` italic, `variable.function` = `12`, f-string interpolation = `6`). Remaining ~5% difference is inherent to TextMate regex grammars vs Tree-sitter ASTs (e.g., leading-underscore `_CONST`, class-body annotated attributes).
- **Diff emphasis:** `plus-emph-style = "green reverse bold"` and `minus-emph-style = "red reverse bold"` use `reverse` so emphasis text automatically takes the terminal's own `BG` (dark on dark themes, light on light themes).
- **Piped `git diff`:** When stdout is a pipe (non-TTY), `git` skips `core.pager`; `preview-theme.sh` pipes `git diff` directly into `delta --paging=never --width="$PREVIEW_COLS"`.

### Yazi (`src/.config/yazi/theme.toml` + `init.lua`)
- **Ratatui color names:** Yazi supports 17 named colors (`"white"` = ANSI 15, `"gray"` = ANSI 7, `"darkgray"` = ANSI 8, `"black"` = ANSI 0) — there is **no `"lightwhite"`** keyword.
- **Mode pill contrast + rounded caps:** Yazi's preset `Status:mode()` reads `style.main:bg()` to paint `sep_left`/`sep_right` (``/``), so `normal_main` cannot drop `bg` for `reversed = true`. Instead, `init.lua` wraps `Status:style()` when `DOTFILES_THEME_VARIANT == "light"` to patch `st.main:fg("white")` (ANSI 15) while keeping `bg`. Alt segments (`normal_alt`, `select_alt`, `unset_alt`, `tabs.inactive`, `progress_normal`) use `fg = "white", bg = "black"`.

### `eza` & `dircolors` (`eza/theme.yml` + `dircolors`)
- **Header underline:** `eza` merges `theme.yml` over built-in defaults (`is_underline: true` on `header`); omitting `is_underline` leaves underlines on, so `header` explicitly sets `is_underline: false`.
- **Broken symlinks:** `eza` overlays `LS_COLORS` from `~/.dircolors` onto `broken_symlink`/`broken_path_overlay`; `ORPHAN` and `MISSING` are set to `01;31` (bold red, no background) instead of `05;30;45` (blinking magenta bg).

### Shell, Preview & Upstream Gogh Caveats
- **Portable `awk`:** Never use GNU-awk-only `strtonum("0x...")` — all scripts use a portable POSIX `hex2dec()` helper.
- **Sticky temporary previews:** Because OSC 4/10/11/12 is global to the terminal, restoring the active palette repaints scrollback. Temporary previews (`-t NAME -p`, `-r -p`, `-t NAME -T -p`) therefore pipe headless output through `_paint_preview_rgb()` (1:1 ANSI→Gogh RGB table lookup, zero color math) so each previewed block keeps its own `BG`, `FG`, and 16 colors in scrollback without altering the live terminal palette. Only interactive `ly`/`lg` (if opened via `y`) temporarily emits OSC and restores `~/.config/osc-palette.sh` on exit.
- **Live reload of lazy-loaded CLI:** Once `set-theme` is called in an open shell, it stays loaded in memory; after editing `~/.config/dotfiles-theme.sh`, run `source ~/.config/dotfiles-theme.sh` in that shell.
- **Upstream Gogh palette quality & `--fix` (`-x`):** Because palettes are emitted untouched by default, 285 of 1,279 community Gogh schemes (22.3%) have at least one broken ANSI slot (21 merge slot `0`/`7` like `Paris`; 128 blend slot `8` into `bg`; 98 blend a normal slot `1–6`; 112 blend a bright slot `9–14` like `Minimal Kiwi Theme`). `set-theme` warns at the end of apply/preview with exact within-theme slot-copy suggestions (`7<-15`, `8<-7`, `9<-1`, etc.). Pass `-x`/`--fix` (works with `-p`) to apply those slot copies without inventing any new colors; `-x` errors on clean themes.
