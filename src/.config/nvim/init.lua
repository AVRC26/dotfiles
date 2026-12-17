-- ============================================================
-- Bootstrap lazy.nvim
-- ============================================================
local lazypath = vim.fn.stdpath("data") .. "/lazy/lazy.nvim"
if not vim.loop.fs_stat(lazypath) then
  vim.fn.system({
    "git", "clone", "--filter=blob:none",
    "https://github.com/folke/lazy.nvim.git",
    "--branch=stable", lazypath,
  })
end
vim.opt.rtp:prepend(lazypath)

-- ============================================================
-- General settings
-- ============================================================
vim.opt.backspace   = "indent,eol,start"
-- OSC52 disabled: MobaXterm renders a garbage character (+q4D73) when it is active.
vim.g.termfeatures  = vim.tbl_extend("force", vim.g.termfeatures or {}, { osc52 = false })
-- Mouse disabled: prevents unintended selection and paste when clicking around the terminal.
vim.opt.mouse       = ""
vim.opt.cursorline  = true
vim.opt.history     = 500
vim.opt.ruler       = true
vim.opt.showmatch   = true
vim.opt.tw          = 80
vim.opt.undolevels  = 1000
vim.opt.wildmode    = "longest,list"
vim.opt.hlsearch    = true
vim.opt.incsearch   = true
vim.opt.smartcase   = true
vim.opt.expandtab   = true
vim.opt.softtabstop = 4
vim.opt.tabstop     = 4
vim.opt.shiftwidth  = 4
-- Line numbers on by default. Toggle with Ctrl+N Ctrl+N.
-- When mouse-selecting to copy, toggle numbers and indent guides off first (Ctrl+I Ctrl+I)
-- to avoid including them in the selection. Yank (v + y) never includes either.
vim.opt.number      = true
vim.opt.foldenable  = false
vim.opt.nuw         = 6
-- 16-color ANSI mode: lets Gogh OSC 4/10/11/12 drive Neovim colors live.
vim.opt.termguicolors = false
vim.o.background      = (vim.env.DOTFILES_THEME_VARIANT == "light") and "light" or "dark"
vim.g.mapleader       = ","

-- auto-create parent directories when saving a new file
vim.api.nvim_create_autocmd("BufWritePre", {
  callback = function()
    local dir = vim.fn.expand("<afile>:p:h")
    if vim.fn.isdirectory(dir) == 0 then
      vim.fn.mkdir(dir, "p")
    end
  end,
})

-- return to last cursor position when reopening a file
vim.api.nvim_create_autocmd("BufReadPost", {
  callback = function()
    local mark = vim.api.nvim_buf_get_mark(0, '"')
    if mark[1] > 0 and mark[1] <= vim.api.nvim_buf_line_count(0) then
      vim.api.nvim_win_set_cursor(0, mark)
    end
  end,
})

-- strip trailing whitespace on save
vim.api.nvim_create_autocmd({ "BufRead", "BufWrite" }, {
  callback = function()
    if not vim.bo.binary then
      vim.cmd([[silent! %s/\s\+$//ge]])
    end
  end,
})

-- ============================================================
-- Keymaps
-- ============================================================
local map = vim.keymap.set
map("c", "w!!", "w !sudo tee % > /dev/null")
map("n", "<C-N><C-N>", ":set invnumber<CR>")
-- Toggle indent guides (Ctrl+I Ctrl+I). Turn off before mouse-selecting to avoid
-- copying the guide characters (▎) into the clipboard.
map("n", "<C-I><C-I>", ":IBLToggle<CR>", { silent = true })
map("n", "<Space>", "zA")
map("v", "<Space>", "zA")
map("n", "<C-x>", "za")
map("v", "<C-x>", "za")
map("n", "<S-n>", ":BufferLineCycleNext<CR>", { silent = true })
map("n", "<S-p>", ":BufferLineCyclePrev<CR>", { silent = true })
map("n", "<S-t>", ":enew<CR>",               { silent = true })
map("n", "<S-x>", ":bd<CR>",                 { silent = true })
map("n", "<S-v>", ":vsplit<CR>",             { silent = true })
map("n", "<S-h>", ":split<CR>",              { silent = true })

-- ============================================================
-- Colorscheme (16-color ANSI — follows active Gogh terminal palette)
-- ============================================================
vim.cmd.colorscheme("ansi")

-- ============================================================
-- Plugins
-- ============================================================
require("lazy").setup({

  -- ── Navigation & search ───────────────────────────────────
  {
    "nvim-telescope/telescope.nvim",
    dependencies = { "nvim-lua/plenary.nvim" },
    config = function()
      require("telescope").setup({})
      local b = require("telescope.builtin")
      vim.keymap.set("n", "<C-p>",     b.find_files,  { desc = "find files" })
      vim.keymap.set("n", "<leader>f", b.live_grep,   { desc = "live grep" })
      vim.keymap.set("n", "<leader>b", b.buffers,     { desc = "buffers" })
      vim.keymap.set("n", "<leader>t", b.grep_string, { desc = "grep word under cursor" })
    end,
  },
  {
    "nvim-tree/nvim-web-devicons",
    lazy = false,
    config = function()
      require("nvim-web-devicons").setup({
        default      = true,   -- fallback glyph for unknown filetypes
        color_icons  = true,   -- per-icon highlight colours
        strict       = true,   -- filename match first, then extension
      })
    end,
  },
  {
    "nvim-tree/nvim-tree.lua",
    dependencies = { "nvim-tree/nvim-web-devicons" },
    config = function()
      -- Disable netrw so nvim-tree owns directory views
      vim.g.loaded_netrw       = 1
      vim.g.loaded_netrwPlugin = 1

      -- Must be called BEFORE nvim-tree.setup() — devicons ignores any
      -- setup() call after the first one (see nvim-web-devicons known issues).
      require("nvim-web-devicons").setup({
        default     = true,
        color_icons = true,
        strict      = true,
      })

      local _is_nonerd = false
      do
        local _tf = io.open((os.getenv("HOME") or "") .. "/.config/dotfiles-starship-template", "r")
        if _tf then
          _is_nonerd = ((_tf:read("*l") or ""):gsub("%s+", "") == "nonerd")
          _tf:close()
        end
      end

      require("nvim-tree").setup({
        renderer = {
          group_empty   = true,
          highlight_git = true,
          icons = {
            show = {
              file         = not _is_nonerd,
              folder       = true,
              folder_arrow = true,
              git          = true,
            },
            -- Override git status with plain Unicode; when nonerd template is active,
            -- also replace folder/arrow glyphs with monochrome Unicode (zero PUA).
            glyphs = _is_nonerd and {
              default = "▪",
              symlink = "↳",
              folder = {
                arrow_closed = "▸",
                arrow_open   = "▾",
                default      = "❏",
                open         = "▫",
                empty        = "▫",
                empty_open   = "▫",
                symlink      = "↳",
                symlink_open = "↳",
              },
              git = {
                unstaged  = "✗",
                staged    = "✓",
                unmerged  = "⚠",
                renamed   = "➜",
                untracked = "★",
                deleted   = "✘",
                ignored   = "◌",
              },
            } or {
              git = {
                unstaged  = "✗",
                staged    = "✓",
                unmerged  = "⚠",
                renamed   = "➜",
                untracked = "★",
                deleted   = "✘",
                ignored   = "◌",
              },
            },
          },
        },
      })
      vim.keymap.set("n", "<C-n>", ":NvimTreeToggle<CR>", { silent = true })
    end,
  },
  {
    "akinsho/bufferline.nvim",
    version = "*",
    dependencies = { "nvim-tree/nvim-web-devicons" },
    config = function()
      local _is_nonerd = false
      do
        local _tf = io.open((os.getenv("HOME") or "") .. "/.config/dotfiles-starship-template", "r")
        if _tf then
          _is_nonerd = ((_tf:read("*l") or ""):gsub("%s+", "") == "nonerd")
          _tf:close()
        end
      end
      require("bufferline").setup({
        options = {
          diagnostics         = false,
          show_buffer_icons   = not _is_nonerd,   -- file-type icons from nvim-web-devicons
          show_buffer_close_icons = false,
          show_close_icon     = false,
          offsets = {{
            filetype  = "NvimTree",
            text      = "Files",
            highlight = "Directory",
            separator = true,
          }},
        },
      })
    end,
  },

  -- ── Treesitter — syntax highlighting + smart indent ──────
  -- Uses `main` branch (Neovim 0.12 native `vim.treesitter.start()` +
  -- `tree-sitter` CLI for parser compilation).
  {
    "nvim-treesitter/nvim-treesitter",
    lazy = false,
    branch = "main",
    build = ":TSUpdate",
    config = function()
      local ok, ts = pcall(require, "nvim-treesitter")
      if not ok then return end   -- plugin not yet installed; silent on first launch
      ts.setup({})

      -- Parsers for the active stack; add more with :TSInstall <lang>
      local languages = {
        -- Languages
        "python",
        "javascript",      -- JS + JSX
        "typescript",      -- TypeScript
        "tsx",             -- React TSX (Next.js components)
        "lua",
        "powershell",
        "sql",
        -- Infrastructure / config
        "hcl",             -- Terraform (.tf / .tfvars)
        "terraform",
        "dockerfile",
        "helm",
        "yaml",
        "toml",
        -- Web
        "css",
        "html",
        "htmldjango",
        "http",
        "jinja",
        "jinja_inline",
        -- Data / markup
        "json",
        "xml",
        "csv",
        "markdown",
        "markdown_inline",
        -- Tooling
        "regex",
        "jq",
        "mermaid",
      }

      -- Install only parsers not already present (requires `tree-sitter` CLI)
      if vim.fn.executable("tree-sitter") == 1 then
        local installed = {}
        for _, lang in ipairs(ts.get_installed and ts.get_installed() or {}) do
          installed[lang] = true
        end
        local missing = {}
        for _, lang in ipairs(languages) do
          if not installed[lang] then
            table.insert(missing, lang)
          end
        end
        if #missing > 0 then
          local task = ts.install(missing)
          -- Block during headless install (init-dotfiles.sh) so parsers finish
          -- compiling before Neovim exits; stay async on interactive launches.
          if task and task.wait and #vim.api.nvim_list_uis() == 0 then
            task:wait(300000)
          end
        end
      end

      -- Activate Neovim's native treesitter highlighting and indent on every filetype
      vim.api.nvim_create_autocmd("FileType", {
        callback = function(ev)
          if pcall(vim.treesitter.start, ev.buf) then
            vim.bo[ev.buf].indentexpr = "v:lua.require'nvim-treesitter'.indentexpr()"
          end
        end,
      })
    end,
  },

  -- ── Git ───────────────────────────────────────────────────
  {
    "lewis6991/gitsigns.nvim",
    config = function() require("gitsigns").setup() end,
  },
  {
    "sindrets/diffview.nvim",
    dependencies = { "nvim-tree/nvim-web-devicons" },
    cmd = {
      "DiffviewOpen",
      "DiffviewClose",
      "DiffviewToggleFiles",
      "DiffviewFocusFiles",
      "DiffviewFileHistory",
    },
    keys = {
      { "<leader>gd", "<cmd>DiffviewOpen<cr>",            desc = "Diffview: open diff / merge UI" },
      { "<leader>gh", "<cmd>DiffviewFileHistory %<cr>",   desc = "Diffview: current file history" },
      { "<leader>gH", "<cmd>DiffviewFileHistory<cr>",     desc = "Diffview: repo commit history" },
      { "<leader>gq", "<cmd>DiffviewClose<cr>",           desc = "Diffview: close" },
    },
    opts = {
      view = {
        merge_tool = {
          layout = "diff3_mixed", -- OURS | THEIRS on top, editable MERGED below
          disable_diagnostics = true,
        },
      },
    },
  },

  -- ── UI ────────────────────────────────────────────────────
  {
    "nvim-lualine/lualine.nvim",
    config = function()
      -- Explicit 16-color ANSI theme: reverse mode pills use terminal BG as text
      -- (works on 100% of dark & light themes even when slots 7/15 are dark).
      local ansi_lualine = {
        normal   = {
          a = { fg = 4, bg = "NONE", gui = "bold,reverse" },
          b = { fg = "NONE", bg = "NONE" },
          c = { fg = "NONE", bg = "NONE" },
        },
        insert   = {
          a = { fg = 2, bg = "NONE", gui = "bold,reverse" },
          b = { fg = "NONE", bg = "NONE" },
          c = { fg = "NONE", bg = "NONE" },
        },
        visual   = {
          a = { fg = 5, bg = "NONE", gui = "bold,reverse" },
          b = { fg = "NONE", bg = "NONE" },
          c = { fg = "NONE", bg = "NONE" },
        },
        replace  = {
          a = { fg = 1, bg = "NONE", gui = "bold,reverse" },
          b = { fg = "NONE", bg = "NONE" },
          c = { fg = "NONE", bg = "NONE" },
        },
        command  = {
          a = { fg = 3, bg = "NONE", gui = "bold,reverse" },
          b = { fg = "NONE", bg = "NONE" },
          c = { fg = "NONE", bg = "NONE" },
        },
        inactive = {
          a = { fg = 8, bg = "NONE" },
          b = { fg = 8, bg = "NONE" },
          c = { fg = 8, bg = "NONE" },
        },
      }
      local _is_nonerd = false
      do
        local _tf = io.open((os.getenv("HOME") or "") .. "/.config/dotfiles-starship-template", "r")
        if _tf then
          _is_nonerd = ((_tf:read("*l") or ""):gsub("%s+", "") == "nonerd")
          _tf:close()
        end
      end
      require("lualine").setup({
        options = {
          theme                = ansi_lualine,
          icons_enabled        = not _is_nonerd,
          section_separators   = _is_nonerd and { left = "", right = "" } or { left = "", right = "" },
          component_separators = _is_nonerd and { left = "│", right = "│" } or { left = "", right = "" },
        },
        sections = {
          lualine_a = { "mode" },
          lualine_b = {
            { "branch", icon = _is_nonerd and "⎇" or "" },
            { "diff",
              symbols = _is_nonerd
                and { added = "+", modified = "~", removed = "-" }
                or  { added = " ", modified = " ", removed = " " },
            },
          },
          lualine_c = { { "filename", symbols = { modified = " ●", readonly = _is_nonerd and " [RO]" or " ", unnamed = "[No Name]" } } },
          lualine_x = { { "filetype", icon_only = false } },
          lualine_y = { "progress" },
          lualine_z = { "location" },
        },
      })
    end,
  },
  {
    "lukas-reineke/indent-blankline.nvim",
    main = "ibl",
    config = function() require("ibl").setup() end,
  },

}, {
  ui = { border = "rounded" },
})
