# TODO

- [Neovim: Clipboard / copy-paste across SSH, WSL, and Windows](#neovim-clipboard--copy-paste-across-ssh-wsl-and-windows)
- [Bat / Delta: Optional static dotfiles-ansi.tmTheme](#bat--delta-optional-static-dotfiles-ansitmtheme)
- [Windows Setup Improvements](#windows-setup-improvements)
- [Neovim: Key Map](#neovim-key-map)
- [Neovim: Extras](#neovim-extras)
- [Neovim: Plugins](#neovim-plugins)
- [Tools: btop (install + theme sync)](#tools-btop-install--theme-sync)
- [Remote Access: SSHFS (Nice-to-Have)](#remote-access-sshfs-nice-to-have)

---

## Neovim: Clipboard / copy-paste across SSH, WSL, and Windows

Current state is a set of workarounds (OSC52 disabled, mouse disabled, manual number/indent toggles before selecting). Needs a proper solution per environment:

- **SSH:** no clipboard bridge over plain SSH without a tool on the server. Options: `xclip`/`xsel` + `ssh -X`, or `win32yank` on WSL-backed servers. Investigate OSC52 paste support per terminal (Windows Terminal, MobaXterm settings).
- **WSL:** currently uses native Windows clipboard via `unnamedplus` — verify this works correctly after the mouse disable change.
- **Windows native:** uses native clipboard — confirm right-click paste works in all terminals (Windows Terminal, MobaXterm).
- **Goal:** right-click paste from host → remote Neovim should just work, with no garbage characters, no timeouts, no manual mode switching.

## Bat / Delta: Optional static dotfiles-ansi.tmTheme
- Built-in `bat --theme=ansi` works cleanly on dark and light Gogh schemes but renders `# comment` in green (ANSI slot 2) instead of muted grey italic (ANSI slot 8)
- Optional follow-up: ship one static ANSI-indexed `dotfiles-ansi.tmTheme` (built once at install via `bat cache --build`) so `bat`, `bat.yazi`, and `git-delta` match Neovim's `colors/ansi.lua` grey italic comments 1:1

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

## Tools: btop (install + theme sync)
- Install `btop` (https://github.com/aristocratos/btop) in `init-dotfiles.sh` and `setup-windows.ps1`
- Configure `btop` with `color_theme = "TTY"` (16-color ANSI) so it automatically follows the active Gogh OSC palette

## Remote Access: SSHFS (Nice-to-Have)
- Optional helper/setup for mounting remote Linux filesystems locally over SSH (`sshfs` on Linux/macOS, `sshfs-win` on Windows) when a local GUI file manager or editor is preferred alongside terminal access
