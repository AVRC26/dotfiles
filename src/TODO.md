# TODO

- [Neovim: Clipboard / copy-paste across SSH, WSL, and Windows](#neovim-clipboard--copy-paste-across-ssh-wsl-and-windows)
- [Terminal: Alacritty](#terminal-alacritty)
- [Terminal: Gogh color scheme integration](#terminal-gogh-color-scheme-integration)
- [Windows Setup Improvements](#windows-setup-improvements)
- [Neovim: Key Map](#neovim-key-map)
- [Neovim: Extras](#neovim-extras)
- [Neovim: Plugins](#neovim-plugins)
- [Bat / Delta: Sync .tmTheme Syntax Highlights from Neovim](#bat--delta-sync-tmtheme-syntax-highlights-from-neovim)
- [Preview: Add Yazi, Lazygit, bat & eza to preview-themes.py](#preview-add-yazi-lazygit-bat--eza-to-preview-themespy)
- [Tools: btop (install + theme sync)](#tools-btop-install--theme-sync)
- [Dep reduction: zig + curl fonts + bash theme fallback](#dep-reduction-zig--curl-fonts--bash-theme-fallback)
- [Remote Access: SSHFS (Nice-to-Have)](#remote-access-sshfs-nice-to-have)

---

## Neovim: Clipboard / copy-paste across SSH, WSL, and Windows

Current state is a set of workarounds (OSC52 disabled, mouse disabled, manual number/indent toggles before selecting). Needs a proper solution per environment:

- **SSH:** no clipboard bridge over plain SSH without a tool on the server. Options: `xclip`/`xsel` + `ssh -X`, or `win32yank` on WSL-backed servers. Investigate OSC52 paste support per terminal (Windows Terminal, MobaXterm settings).
- **WSL:** currently uses native Windows clipboard via `unnamedplus` — verify this works correctly after the mouse disable change.
- **Windows native:** uses native clipboard — confirm right-click paste works in all terminals (Windows Terminal, MobaXterm).
- **Goal:** right-click paste from host → remote Neovim should just work, with no garbage characters, no timeouts, no manual mode switching.
## Terminal: Alacritty
- Evaluate and integrate Alacritty as the default terminal: https://github.com/alacritty/alacritty
- Cross-platform (Linux, macOS, Windows), GPU-accelerated, minimal, configured via YAML/TOML
- Wire `set-theme` to render an `alacritty.toml` color scheme from the active palette
- Supports OSC 4/10/11 dynamic ANSI palette (slots 0–15 + fg/bg) over SSH and locally — unlocks full theming for Lazygit's hardcoded ANSI elements (staged `A`/`M`, commit hashes, panel background) and other ANSI-based TUIs (upstream Lazygit tracking: https://github.com/jesseduffield/lazygit/discussions/5128, https://github.com/jesseduffield/lazygit/issues/4560)
- Also fixes the Yazi / `bat.yazi` / `delta` background limitation: Yazi's `[app] overall` is intentionally kept transparent so `\x1b[0m` resets from `bat.yazi` and `delta` don't create jagged black boxes on non-OSC-11 terminals (e.g. Termius, where the terminal bg stays pinned to Preferences); once on an OSC 11 terminal, `set-theme` can push `BG`/`TEXT` + ANSI 0–15 to match Neovim's `Normal` canvas seamlessly across all TUIs


## Terminal: Gogh color scheme integration
- Reference collection of 300+ terminal emulator color schemes (`bg`/`fg`/`cursor` + ANSI slots `0`–`15`): https://github.com/Gogh-Co/Gogh
- Use as a **reference/export format only** (not a color source — Neovim plugins via `palettes.json` stay the single source of truth so custom themes like `bearded`/`oasis`/`bamboo`/`flexoki` never drift)
- Evaluate generating Gogh-compatible or per-terminal profiles (`alacritty.toml`, Windows Terminal JSON, `.minttyrc`, GNOME Terminal, iTerm2) directly from `render-theme.py`

## Windows Setup Improvements
- Review and apply recommendations from https://takken.io/blog/a-modern-terminal-for-windows

## Neovim: Key Map
- Add which-key.nvim for keybinding help popup: https://github.com/folke/which-key.nvim

## Neovim: Extras
- Evaluate snacks.nvim: https://github.com/folke/snacks.nvim

## Neovim: Plugins
- **lualine.nvim** — https://github.com/nvim-lualine/lualine.nvim
  - Use the bubbles preset
  - Read README, identify all options not currently enabled, decide which to enable
- **bufferline.nvim** — https://github.com/akinsho/bufferline.nvim
  - Read README, identify all options not currently enabled, decide which to enable
- Remove vim-fugitive (likely redundant)
- Update credits section to list all used components

## Bat / Delta: Sync .tmTheme Syntax Highlights from Neovim
- Export ~10–12 real Neovim highlight groups (`Comment`, `@string.documentation`, `Keyword`, `Function`, `String`, `Boolean`/`Number`, `Type`, `Operator`, `@variable.parameter`, `Tag`, `Special`) into a `_syntax` block per flavor in `palettes.json` via `get-colors.py --export` (using `nvim --headless` at export time so `set-theme` stays pure Python and instant)
- Wire `_syntax` into `src/.config/bat/theme-template.tmTheme` via `render-theme.py` (with current `SEG`-based fallback if `_syntax` is absent) so all unbundled themes (`tokyonight`, `kanagawa`, `flexoki`, `ayu`, `bamboo`, `bearded`, `oasis`, `onedarkpro`) match Neovim's exact token colors across `bat`, Yazi `bat.yazi`, `whatchanged.yazi`, and `git-delta`
- Map `comment.block.documentation` to `@string.documentation` (falling back to `String`) in `theme-template.tmTheme` so docstrings match Neovim Tree-sitter across languages

## Preview: Add Yazi, Lazygit, bat & eza to preview-themes.py
- **`--bat` / `--eza`:** Non-interactive inline ANSI previews (pure stdlib; `--bat` also exercises the exact syntax theme used by `bat.yazi`)
- **`--yazi` / `--lazygit` (opt-in interactive):** Neither TUI has a headless stdout mode like `nvim --headless`; cleanest pure-stdlib approach is rendering temp `YAZI_CONFIG_HOME` / `LG_CONFIG_FILE` (+ temp git repo) and launching the real TUI full-screen (`q` advances to next theme)
- **Alternative (non-interactive inline):** Capture a single frame via detached `tmux capture-pane -e -p` or Python `pyte` (adds an external dependency + async-fetcher sleep delay), or render an inline ANSI swatch card for borders/tabs/selection bars

## Tools: btop (install + theme sync)
- Install `btop` (https://github.com/aristocratos/btop) in `init-dotfiles.sh` and `setup-windows.ps1`
- Sync our theme palettes to `btop` `.theme` files via `set-theme` / `render-theme.py`

## Dep reduction: zig + curl fonts + bash theme fallback
Plan: [src/plans/bash-fallback-zig-fonts.md](plans/bash-fallback-zig-fonts.md)

- [x] WS1 — `install_zig()` in `init-dotfiles.sh`; add `compilers={"zig"}` to `nvim/init.lua`; remove gcc prereq
- [ ] WS2 — Rewrite `install_nerd_font()` to curl individual `.ttf` files; remove unzip prereq
- [ ] WS3 — Add `generate-sh` subcommand to `render-theme.py`; generate and commit `palettes.sh`
- [ ] WS4 — Write `render-theme.sh` bash fallback
- [ ] WS5 — Wire python-first / bash-fallback in `apply_dotfiles()` and `set-theme` wrapper
- [ ] WS6 — Update `README.md`, `src/README.md`, `src/THEMES.md`

## Remote Access: SSHFS (Nice-to-Have)
- Optional helper/setup for mounting remote Linux filesystems locally over SSH (`sshfs` on Linux/macOS, `sshfs-win` on Windows) when a local GUI file manager or editor is preferred alongside terminal access
