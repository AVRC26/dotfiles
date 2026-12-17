-- Yazi startup plugins — managed by dotfiles.

require("full-border"):setup({
	set = "rounded",
})

-- Auto-vertical layout (< 100 cols) + Alt+v manual toggle (top: parent | current, bottom: preview)
require("vertical-layout"):setup({
	threshold = 100,
	top_pct = 30,
})

-- Detect nonerd mode from active Starship template (no env var required)
local _is_nonerd = false
do
	local _h = os.getenv("HOME") or os.getenv("USERPROFILE") or ""
	local _tf = io.open(_h .. "/.config/dotfiles-starship-template", "r")
	if _tf then
		local _t = (_tf:read("*l") or ""):gsub("%s+", "")
		_tf:close()
		_is_nonerd = (_t == "nonerd")
	end
end

-- Inherit [filetype] row color for all icons (matches eza — preserves all Nerd Font glyphs without hardcoded rainbow colors)
function Entity:icon()
	if _is_nonerd then
		if self._file.cha.is_dir then
			return "❏ "
		elseif self._file.cha.is_link then
			return "↳ "
		end
		return "▪ "
	end
	local icon = th.icon and th.icon.match
		and th.icon:match(self._file, { hovered = self._file.is_hovered })
		or (self._file.icon and self._file:icon())
	return icon and (icon.text .. " ") or ""
end

require("git"):setup()

require("detailed"):setup()

require("smart-enter"):setup({
	open_multi = true,
})

require("repo-status"):setup(_is_nonerd and {
	icon = "⎇ ",
	signs = {
		conflicted = "!",
		untracked  = "?",
		stashed    = "≡",
		modified   = "~",
		staged     = "+",
		renamed    = "»",
		deleted    = "×",
		ahead      = "↑",
		behind     = "↓",
		diverged   = "⇅",
	},
} or {
	icon = " ",
	signs = {
		conflicted = "",
		untracked  = "",
		stashed    = "",
		modified   = "",
		staged     = "",
		renamed    = "",
		deleted    = "",
		ahead      = "",
		behind     = "",
		diverged   = "",
	},
})

-- Use static 16-color ANSI bat theme matching Neovim colors/ansi.lua 1:1
require("bat"):setup({
	style = "numbers,changes",
	theme = "bat-ansi",
})

-- Starship 1-line header derived from the active Starship template by set-theme
local _appdata = os.getenv("APPDATA")
local _home = os.getenv("HOME") or os.getenv("USERPROFILE")
local _yazi_starship = nil
if _appdata and _appdata ~= "" then
	local _p = _appdata .. "\\yazi\\config\\starship.toml"
	local _f = io.open(_p, "r")
	if _f then
		_f:close()
		_yazi_starship = _p
	end
end
if not _yazi_starship and _home and _home ~= "" then
	local _p = _home .. "/.config/yazi/starship.toml"
	local _f = io.open(_p, "r")
	if _f then
		_f:close()
		_yazi_starship = _p
	end
end
require("starship"):setup({
	config_file = _yazi_starship,
})

-- whatchanged.yazi — honors active git-delta theme & side-by-side config
local _wc_opts = {
	notify = false,
	wrap = "words",
	show_filename = false,
	show_status = true,
	show_branch = true,
	diff_style = "side-by-side",
}
if _home and _home ~= "" then
	local _dw = _home .. "/.config/yazi/delta-wrapper.sh"
	local _df = io.open(_dw, "r")
	if _df then
		_df:close()
		_wc_opts.delta = _dw
	end
end
require("whatchanged"):setup(_wc_opts)
