# dotfiles — full reference

This document is the comprehensive reference for everything in `src/`. For the quick-start guide see the [top-level README](../README.md).

---

## Contents

- [State files](#state-files)
- [Profiles](#profiles)
- [Theme system](#theme-system)
- [Development — tests](#development--tests)
- [Terminal font (Nerd Font)](#terminal-font-nerd-font)
- [Neovim key bindings](#neovim-key-bindings)
- [Yazi key bindings](#yazi-key-bindings)
- [Lazygit key bindings](#lazygit-key-bindings)
- [git-delta key bindings](#git-delta-key-bindings)
- [Git tools & plugins](#git-tools--plugins)
- [Neovim plugins](#neovim-plugins)
- [Shell extras](#shell-extras)
- [LSP (optional)](#lsp-optional)
- [Troubleshooting](#troubleshooting)

---

## State files

Every file deployed by the installer is recorded so uninstall is deterministic.

**System state: `/var/lib/dotfiles/`**

```
/var/lib/dotfiles/
  platform          ← "linux" or "win"
  mode              ← "system"
  binary_dir        ← "/usr/local/bin"
  opt_dir           ← "/opt"
  repo_base         ← "/usr/local/share/dotfiles"
  bootstrapped_at   ← ISO-8601 timestamp
  binaries/
    rg              ← installed version
    fzf             ← installed version
    nvim            ← installed version
    nvim_pkg        ← e.g. "nvim-linux-x86_64"
    starship        ← installed version
    delta           ← installed version
    lazygit         ← installed version
    yazi            ← installed version
    bat             ← installed version
    eza             ← installed version
    tree-sitter     ← installed version
  users/
    root/
      installed_at
      home          ← "/root"
      files         ← one absolute path per line
    alice/
      installed_at
      home          ← "/home/alice"
      files         ← one absolute path per line
```

**User-local state: `~/.local/state/dotfiles/`** — same layout, `mode = user-local`.

Before removing shared tools `uninstall --all` checks `users/` and exits with an error if any consumers are still registered. Uninstall each consumer first, or use `--force` to skip the check and remove everything in one go.

---

## Profiles

All Linux installs (bare metal, VM, or WSL) use `src/` as the single dotfile source. The role only controls the default theme and whether `.minttyrc` is deployed (root skips it).

| File | Contents |
|------|---------|
| `.bashrc` | History, PATH, aliases, lazy loader for `set-theme`/`get-theme`, `fzf --color=16`, `ly`, Starship init, OSC sync hook, BCE prompt-streak fix |
| `theme.sh` + `preview-theme.sh` | Deployed to `~/.config/dotfiles-theme.sh` and `~/.config/dotfiles-preview-theme.sh` — pure-Bash Gogh CLI and headless/RGB-sticky theme previewer |
| `.gitconfig` | Git colours via include (`~/.config/git/theme.conf`), aliases, `editor = nvim` — no `[user]` block (prompted at install time) |
| `.config/nvim/init.lua` + `colors/ansi.lua` | Neovim — lazy.nvim, vibrant 16-color ANSI colorscheme (`termguicolors = false`), all functional plugins |
| `.config/nvim/lazy-lock.json` | Pinned plugin commit SHAs — run `:Lazy restore` to reproduce exact versions |
| `.config/starship/` (8 templates) + static ANSI configs (`dircolors`, `git/theme.conf`, `lazygit/config.yml`, `yazi/theme.toml`, `bat/config`, `bat/themes/bat-ansi.tmTheme`, `eza/theme.yml`) | Static 16-color ANSI configs driven live by Gogh OSC 4/10/11/12 |
| `.minttyrc` | mintty terminal config (non-root only) |

| Role | Default Gogh theme | Default Starship template |
|------|--------------------|---------------------------|
| `install root` | `Gruvbox Light` | `sanmue` |
| `install user` / `--user-local` | `Monokai Pro` | `moir` |

Override the default with `--theme` / `--starship-template` on first install (ignored on re-install to preserve the user's active theme):

```bash
sudo ./init-dotfiles.sh install root --theme "Gruvbox Light" --starship-template sanmue
sudo ./init-dotfiles.sh install user alice --theme "Catppuccin Mocha" --starship-template moir
./init-dotfiles.sh install --user-local --theme "Monokai Pro"
```

`~/.config/gogh-themes.tsv` is fetched directly from upstream Gogh on install (and refreshable anytime via `set-theme --update`). `~/.config/osc-palette.sh` is sourced on every shell startup and cross-terminal prompt refresh.

---

## Theme system

`set-theme` switches the active **[Gogh](https://github.com/Gogh-Co/Gogh)** scheme (1,279 dark & light schemes) in `< 5 ms` via pure Bash + **OSC 4/10/11/12** — zero Python required. Because every tool (Starship, Neovim, `bat`, `git-delta`, Lazygit, Yazi, `eza`, `dircolors`, `fzf`) uses static 16-color ANSI configs, switching themes updates every tool live across all open shells.

**Full reference** → **[THEMES.md](THEMES.md)** covers:
- `set-theme` / `Set-Theme` (`--theme`, `--list`, `--search`, `--random`, `--variant`, `--starship-template`, `--preview`, `-T -p`, `--fix`/`-x`, `--update`)
- The shared 16-color ANSI slot contract (`0–15` + `default`), `DOTFILES_THEME_VARIANT`, and per-tool quirks/fixes
- All 8 Starship prompt templates (`powerline`, `pills`, `nerd-font`, `dracula`, `seeker`, `moir`, `sanmue`, `sepan`)

---

## Development — tests

Run the pure-Bash test suite (zero Python; validates shell syntax, static ANSI configs, Lua syntax, and pure-Bash `set-theme` / `get-theme` / `--preview` against isolated fixtures):

```bash
cd /path/to/dotfiles
bash src/tests/test_gogh_theme.sh
```

---

## Terminal font (Nerd Font)

The bootstrap installs two fonts automatically on Linux (including WSL):

| Font | Role |
|------|------|
| **FiraCode Nerd Font** | Primary coding font — all text and most glyphs |
| **Symbols Nerd Font Mono** | Glyphs-only fallback — the OS uses this for any codepoint missing from FiraCode |

Installed to: system → `/usr/local/share/fonts/NerdFonts`, user-local → `~/.local/share/fonts/NerdFonts`.

For macOS, install **both fonts** on the host OS yourself, then point your terminal at FiraCode.

Without a Nerd Font, file/folder/git glyphs in `nvim-tree`, `bufferline`, and `lualine` render as `□` boxes.

### Linux desktop terminals (gnome-terminal, kitty, alacritty, wezterm)

The bootstrap automatically installs both fonts. Set the font in your terminal preferences to **`FiraCode Nerd Font Mono`** (or `FiraCodeNL Nerd Font Mono`). Open a new tab to apply.

### Windows Terminal (WSL)

`setup-windows.ps1 install` automatically installs both fonts to the user font store — no admin required. After running the script:

1. Install **Windows Terminal** from the Microsoft Store.
2. Settings (`Ctrl+,`) → your Ubuntu/WSL profile → **Appearance** → Font face → `FiraCode NFM` → Font size `12` → Save.
3. To make WSL your default: Settings → Startup → Default profile → pick your distro.

### Windows (native — no WSL)

`setup-windows.ps1 install` installs both fonts automatically. Just set the font in your terminal after setup.

### MobaXterm (Windows)

`setup-windows.ps1 install` installs both fonts to the user font store. Set FiraCode in two places in MobaXterm after running the script:

- **Global default:** `Settings` → `Configuration` → `Terminal` tab → "Default font" → pick **`FiraCode NFM`** → OK.
- **Per-session:** right-click your session → `Edit session` → `Terminal settings` tab → "Font" → pick **`FiraCode NFM`** → OK.

Use the `NFM` variant (Nerd Font Mono). Close all open tabs and reopen.

### macOS

```bash
brew install --cask font-fira-code-nerd-font
brew install --cask font-symbols-only-nerd-font
```

Or manually: download `FiraCode.zip` and `NerdFontsSymbolsOnly.zip` from the [release page](https://github.com/ryanoasis/nerd-fonts/releases/latest), extract, double-click every `.ttf` → "Install Font".

- **Terminal.app:** `Terminal` → `Settings…` → profile → `Text` tab → Change… → pick **`FiraCode Nerd Font Mono`**.
- **iTerm2:** `Profiles` → profile → `Text` → font → pick **`FiraCode Nerd Font Mono`**.

### Verify

Inside nvim:

```
:lua print(require'nvim-web-devicons'.get_icon('init.lua', 'lua'))
```

Should print a Lua glyph. For a full visual check:

```
:NvimWebDeviconsHiTest
```

---

## Neovim key bindings

Leader key is `,`.

| Key | Action |
|-----|--------|
| `Ctrl+P` | Telescope: find files |
| `,f` | Telescope: live grep (ripgrep) |
| `,b` | Telescope: open buffers |
| `,t` | Telescope: grep word under cursor |
| `Ctrl+N` | Toggle file tree (nvim-tree) |
| `Shift+N` / `Shift+P` | Next / previous buffer |
| `Shift+T` / `Shift+X` | New buffer / close buffer |
| `Shift+V` / `Shift+H` | Vertical / horizontal split |
| `Space` | Toggle fold (all levels) |
| `Ctrl+X` | Toggle fold (one level) |
| `Ctrl+N Ctrl+N` | Toggle line numbers |
| `Ctrl+I Ctrl+I` | Toggle indent guides |
| `,gd` / `,gq` | Diffview: open diff & 3-way merge UI / close |
| `,gh` / `,gH` | Diffview: current file history / repo commit history |
| `]x` / `[x` *(Diffview merge)* | Jump to next / previous merge conflict |
| `,co` / `,ct` / `,cb` / `,ca` / `dx` *(Diffview merge)* | Choose ours / theirs / base / all / none |
| `w!!` *(command mode)* | Write with sudo |

---

## Yazi key bindings

Launch with `ly` (cd-on-exit shell wrapper) or `yazi`. Press `~` or `F1` inside Yazi for the full interactive help menu.

| Key | Action |
|-----|--------|
| `j` / `k` | Move down / up |
| `h` | Go to parent directory |
| `l` / `Enter` | Enter directory or open file (`smart-enter.yazi`) |
| `J` / `K` | Scroll preview pane down / up |
| `T` | Maximize / restore preview pane (`toggle-pane.yazi`) |
| `Alt+T` | Hide / show preview pane (`toggle-pane.yazi`) |
| `Alt+V` | Toggle vertical / horizontal layout (`vertical-layout.yazi`; auto-vertical below 100 cols) |
| `f` | Jump to file by starting character (`jump-to-char.yazi`) |
| `/` / `s` | Find in current dir / search by name (`fd`) |
| `Space` | Toggle selection on current item |
| `y` / `x` / `p` | Yank (copy) / cut / paste |
| `Ctrl+Y` | Copy selected files to system clipboard (`clipboard.yazi`) |
| `a` / `r` / `d` | Create file or dir (`/` suffix) / rename / delete |
| `c m` | Interactive `chmod` on selected files (`chmod.yazi`) |
| `Ctrl+D` | Diff selected file against hovered file (`diff.yazi`) |
| `g i` | Open Lazygit in current repo (`lazygit.yazi`) |
| `Alt+G a` / `Alt+G r` | Toggle / refresh `whatchanged.yazi` (`git-delta` side-by-side diffs) |
| `Alt+G v` | Toggle diff vs. file preview in `whatchanged.yazi` |
| `Alt+G s` / `Alt+G w` | Show staged / unstaged changes in `whatchanged.yazi` |
| `t` / `Ctrl+W` | New tab / close tab (`close-and-restore-tab.yazi`) |
| `Ctrl+Shift+T` / `t r` | Restore last closed tab / restore interactively |
| `q` / `Q` | Quit and cd into current dir (with `ly`) / quit without cd |

> **Preview Git gutter (`bat.yazi`):** Line numbers and Git gutter markers (`+`, `~`, `_`) in the normal file preview reflect **unstaged** working-tree edits (working tree vs. index). To inspect **staged** diffs, use `Alt+G s` (or `Alt+G a` for all changes) via `whatchanged.yazi`.

---

## Lazygit key bindings

Launch with `lg` or `lazygit` (or `g i` from inside Yazi). Press `?` inside Lazygit for context-sensitive help.

| Key | Action |
|-----|--------|
| `1`–`5` | Jump to panel (Status, Files, Branches, Commits, Stash) |
| `h` / `l` or `Tab` | Switch panel left / right |
| `j` / `k` | Move down / up in list |
| `Space` | Stage / unstage file (or hunk/line inside patch view) |
| `a` | Stage / unstage all files |
| `Enter` | Drill into file hunks (stage individual lines/hunks) |
| `d` | Discard changes / delete item |
| `c` | Commit staged changes (`Shift+C` opens `$EDITOR`) |
| `A` | Amend last commit |
| `p` / `P` | Pull / Push |
| `n` / `Space` *(Branches)* | New branch / checkout branch |
| `s` *(Files)* / `Space` *(Stash)* | Stash changes / apply stash |
| `/` | Filter / search in current panel |
| `PgUp` / `PgDn` | Scroll diff preview (`git-delta`) up / down |
| `E` *(Files)* | Open `diffview.nvim` 3-way merge/diff UI in Neovim (`nvim -c DiffviewOpen`) |
| `q` | Quit |

---

## git-delta key bindings

Active automatically as `core.pager` for `git diff`, `git show`, and `git log -p` (with `navigate = true` enabled).

| Key | Action |
|-----|--------|
| `n` / `N` | Jump to next / previous diff hunk or file |
| `j` / `k` | Scroll down / up one line |
| `d` / `u` | Scroll down / up half a page |
| `Space` / `b` | Page down / up |
| `g` / `G` | Top / bottom of diff |
| `/<pattern>` | Search forward (`n` / `N` for matches when searching) |
| `q` | Quit pager |

### eza shell aliases

When `eza` is installed, `ll`, `la`, and `lt` use `eza --icons=auto --git --group-directories-first` with colors rendered to `~/.config/eza/theme.yml` by `set-theme` (`ls` and `l` stay standard `ls`):

| Alias | Action |
|-------|--------|
| `ll` | Long listing with hidden files, icons, and git status |
| `la` | Grid listing with hidden files, icons, and git status |
| `lt` | 2-level tree view with icons and git status |

---

## Git tools & plugins

Overview of every Git-aware CLI tool and plugin installed across the shell, Yazi, and Neovim.

### Terminal / Shell CLI

| Tool | Trigger | What it does | Theme source |
|------|---------|--------------|--------------|
| **`git-delta`** | Automatic on `git diff`, `git show`, `git log -p`, `git add -p` | Side-by-side syntax-highlighted diffs (`n`/`N` jumps hunks) | `~/.config/git/theme.conf` (`[delta "theme-colors"]`) |
| **`lazygit`** | `lg` or `lazygit` | Interactive Git TUI (stage files/hunks/lines, commit, branch, rebase, stash, push/pull); renders diffs with `git-delta` | `~/.config/lazygit/config.yml` |
| **`eza`** | `ll`, `la`, `lt` | File and tree listings with Git file status (`--git`); `ll` also shows repository branch and clean/dirty status (`--git-repos`) | `~/.config/eza/theme.yml` |
| **`bat`** | `bat <file>` | Syntax-highlighted file viewer with line numbers and unstaged Git gutter (built-in `bat` theme when available, generated `.tmTheme` otherwise) | `~/.config/bat/config` |
| **`starship`** | Shell prompt | Shows current branch, commit, and Nerd Font Git status counts | `~/.config/starship.toml` |

### Yazi plugins (Git-related)

| Plugin | Trigger | Scope / What it shows | Notes |
|--------|---------|-----------------------|-------|
| **`git.yazi`** | Automatic | Inside a repo: Git status badges next to files and subfolders | Inactive in non-repo parent folders |
| **`repo-status.yazi`** | Automatic | In a parent workspace directory: branch and Starship-matched status icons next to each child repo folder | Complements `git.yazi`; activates on subdirectories that are `.git` repos |
| **`bat.yazi`** | Automatic (file preview) | Normal file preview with line numbers and unstaged Git gutter (`+`, `~`, `_`) | Diffs working tree vs. index (clears once staged) |
| **`whatchanged.yazi`** | `Alt+G a` (all), `Alt+G s` (staged), `Alt+G w` (unstaged), `Alt+G v` (toggle diff/file), `Alt+G r` (refresh) | Dedicated Git-changes view with side-by-side `git-delta` diffs in the preview pane | Shows both staged and unstaged diffs using the active `git-delta` theme |
| **`lazygit.yazi`** | `g i` | Opens full Lazygit inside Yazi for staging, committing, and branching | Best for performing Git actions |
| **`diff.yazi`** | `Ctrl+D` | Diffs a selected file against the hovered file and copies the patch | Works on any two files (not Git-specific) |

### Neovim (Git-related)

| Plugin | Trigger | What it does |
|--------|---------|--------------|
| **`gitsigns.nvim`** | Automatic | Live Git gutter signs inside open buffers |
| **`diffview.nvim`** | `,gd` (Neovim) or `E` (Lazygit Files panel) | Syntax-highlighted 3-way merge-conflict resolver (`diff3_mixed`) and file/repo diff history |
| **`nvim-tree.lua`** | `Ctrl+N` | Git status icons (`✗`, `✓`, `★`, etc.) in the sidebar file tree |
| **`lualine.nvim`** | Automatic | Current branch and added/modified/removed counts in the statusline |

### When to use which

- **Browsing a workspace folder of multiple repos** → `repo-status.yazi` flags which repos are dirty.
- **Browsing inside a repo** → `git.yazi` marks changed files; `bat.yazi` shows unstaged gutter markers in preview.
- **Reviewing staged or unstaged diffs in Yazi** → `Alt+G a` / `Alt+G s` (`whatchanged.yazi` + `git-delta`).
- **Staging, committing, branching, or rebasing** → `g i` (from Yazi) or `lg` (from terminal) → Lazygit.
- **Resolving merge conflicts with syntax highlighting** → `E` in Lazygit's Files panel (or `,gd` inside Neovim) → `diffview.nvim`.

---

## Neovim plugins

All plugins are managed by lazy.nvim and defined in `src/.config/nvim/init.lua`. They install on first `nvim` launch, or via `:Lazy sync`.

**Version pinning:** `src/.config/nvim/lazy-lock.json` is committed to this repo. Run `:Lazy restore` inside Neovim to install the exact pinned commit of every plugin. Run `:Lazy update` to upgrade and write a new lockfile, then commit it.

> **Tree-sitter:** parsers are compiled using `zig`, which the installer fetches automatically. No `gcc` required.

### lazy.nvim

**[folke/lazy.nvim](https://github.com/folke/lazy.nvim)** — plugin manager.

| Command | Effect |
|---------|--------|
| `:Lazy` | Open UI |
| `:Lazy sync` | Install missing, update existing, remove unused |
| `:Lazy update` | Update all plugins |
| `:Lazy clean` | Remove unused plugins |
| `:Lazy health` | Run health checks |
| `:Lazy profile` | Show startup time per plugin |

Inside `:Lazy`: `Enter` expand, `u` update, `x` clean, `q` close, `?` help.

#### Colorscheme (`colors/ansi.lua`)

Neovim runs with `termguicolors = false` and loads `src/.config/nvim/colors/ansi.lua`, which maps all core UI, Treesitter captures, diagnostics, `gitsigns`, and `diffview.nvim` groups strictly to ANSI slots `0–15` + `NONE` (plus `bold`/`italic`/`underline`/`reverse`). Switching themes via `set-theme` updates even already-open Neovim windows live via OSC 4/10/11/12, and `DOTFILES_THEME_VARIANT` automatically sets `vim.o.background`.

### Tree-sitter

**[nvim-treesitter/nvim-treesitter](https://github.com/nvim-treesitter/nvim-treesitter)** — accurate syntax highlighting.

Parsers installed automatically: `python`, `hcl`, `javascript`, `typescript`, `tsx`, `css`, `json`, `lua`, `markdown`, and more (see `languages` in `src/.config/nvim/init.lua`).

Add a parser: `:TSInstall <lang>`. List all: `:TSInstallInfo`.

### Telescope

**[nvim-telescope/telescope.nvim](https://github.com/nvim-telescope/telescope.nvim)** — fuzzy finder. Requires ripgrep for live grep.

Inside a picker: `Ctrl+N`/`↓` down · `Ctrl+P`/`↑` up · `Enter` open · `Ctrl+V` vsplit · `Ctrl+X` split · `Esc` close · `?` all mappings.

### nvim-tree

**[nvim-tree/nvim-tree.lua](https://github.com/nvim-tree/nvim-tree.lua)** — file explorer. Toggle: `Ctrl+N`

| Key | Action |
|-----|--------|
| `Enter` / `o` | Open / expand-collapse |
| `a` | New file or dir (end with `/` for dir) |
| `d` / `r` | Delete / rename |
| `x` / `c` / `p` | Cut / copy / paste |
| `y` / `Y` / `gy` | Filename / relative path / absolute path |
| `R` | Refresh |
| `H` / `I` | Toggle dotfiles / gitignored |
| `g?` | All key mappings |

### bufferline.nvim

**[akinsho/bufferline.nvim](https://github.com/akinsho/bufferline.nvim)** — open buffers as a tab bar.

`Shift+N`/`Shift+P` next/prev · `Shift+T`/`Shift+X` new/close.

Commands: `:BufferLinePick` · `:BufferLinePickClose` · `:BufferLineSortByDirectory`

### lualine.nvim

**[nvim-lualine/lualine.nvim](https://github.com/nvim-lualine/lualine.nvim)** — status bar. Uses `theme = "auto"` — picks up the active colorscheme automatically.

### indent-blankline.nvim

**[lukas-reineke/indent-blankline.nvim](https://github.com/lukas-reineke/indent-blankline.nvim)** — vertical indent guides.

Commands: `:IBLToggle` · `:IBLToggleScope`

### gitsigns.nvim

**[lewis6991/gitsigns.nvim](https://github.com/lewis6991/gitsigns.nvim)** — gutter signs for added (`│` green), changed (`│` yellow), deleted (`_`/`‾` red).

```lua
local gs = require("gitsigns")
vim.keymap.set("n", "]c", gs.next_hunk)
vim.keymap.set("n", "[c", gs.prev_hunk)
vim.keymap.set("n", "<leader>hs", gs.stage_hunk)
vim.keymap.set("n", "<leader>hr", gs.reset_hunk)
vim.keymap.set("n", "<leader>hp", gs.preview_hunk)
vim.keymap.set("n", "<leader>hb", function() gs.blame_line({ full = true }) end)
vim.keymap.set("n", "<leader>hd", gs.diffthis)
```

### diffview.nvim

**[sindrets/diffview.nvim](https://github.com/sindrets/diffview.nvim)** — 3-way merge-conflict UI (`diff3_mixed`: `OURS | THEIRS` above, editable `MERGED` below) and repo/file diff history. Inherits the active Neovim colorscheme and Treesitter highlighting automatically (including native Catppuccin integration).

| Key | Action |
|-----|--------|
| `,gd` / `,gq` | Open / close Diffview (`:DiffviewOpen` / `:DiffviewClose`) |
| `,gh` / `,gH` | Current file history / full repo commit history |
| `E` *(in Lazygit Files panel)* | Launch `nvim -c DiffviewOpen` directly from `lg` |
| `]x` / `[x` | Next / previous merge conflict |
| `,co` / `,ct` / `,cb` / `,ca` / `dx` | Pick ours / theirs / base / all / none |

---

## Shell extras

Defined in `.bashrc`:

| Alias | Expands to |
|-------|-----------|
| `gs` | `git status` |
| `gd` | `git diff` |
| `ga` | `git add` |
| `gc` | `git commit -m` |
| `gk` | `git checkout` |
| `l` / `ll` | `ls -l` / `ls -lart` |
| `vi` | `nvim` |
| `k` | `kubectl` |
| `tf` | `terraform` |
| `dc` | `docker compose` |
| `activate` | `source .venv/bin/activate` |
| `Ctrl+R` | fzf shell history search |
| `Ctrl+T` | fzf file picker |

---

## LSP (optional)

The config ships minimal — themes, navigation, git, UI. Extend `~/.config/nvim/init.lua` to add LSP.

**Suggested lazy.nvim additions:**

```lua
{ "williamboman/mason.nvim" },
{ "williamboman/mason-lspconfig.nvim" },
{ "neovim/nvim-lspconfig" },
{ "saghen/blink.cmp" },   -- fast Rust completion
```

**Common language servers (`:MasonInstall <name>`):**

| Server | Language |
|--------|----------|
| `pyright` | Python |
| `ts_ls` | TypeScript / JS |
| `tailwindcss` | Tailwind |
| `bashls` | Bash |
| `html` / `cssls` / `jsonls` / `yamlls` | Web / config |
| `dockerls` | Dockerfile |

---

## Troubleshooting

**`nvim` not found during Lazy sync** — run `bootstrap` first, then verify:

```bash
ls -la /usr/local/bin/nvim && /usr/local/bin/nvim --version
```

**Fonts look wrong (missing icons / `□` boxes)** — your terminal isn't using a Nerd Font, or it isn't set in all required places. On Windows, `setup-windows.ps1 install` installs both fonts to the user font store automatically. If glyphs still show as boxes, restart your terminal and verify the font is set to `FiraCode NFM` in all required places (for MobaXterm: both global config and per-session settings).

**Uninstall fails — consumers still registered:**

`uninstall --all` blocks if users still have dotfiles installed. Either uninstall each consumer first:

```bash
sudo /usr/local/share/dotfiles/src/init-dotfiles.sh uninstall user alice
sudo /usr/local/share/dotfiles/src/init-dotfiles.sh uninstall root
sudo /usr/local/share/dotfiles/src/init-dotfiles.sh uninstall --all
```

Or skip the check and remove everything at once:

```bash
sudo /usr/local/share/dotfiles/src/init-dotfiles.sh uninstall --all --force
```

**Inspect state:**

```bash
ls /var/lib/dotfiles/users/
cat /var/lib/dotfiles/users/alice/files
```


**Git colors not showing** — verify the include is registered:

```bash
git config --global --list | grep include
cat ~/.config/git/theme.conf
```

If missing: `git config --global include.path ~/.config/git/theme.conf`

**Repo out of date after bootstrap:**

```bash
sudo git -C /usr/local/share/dotfiles pull --depth 1
```
