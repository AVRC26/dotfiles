-- Yazi startup plugins — managed by dotfiles.

require("full-border"):setup({
	set = "rounded",
})

-- Auto-vertical layout (< 100 cols) + Alt+v manual toggle (top: parent | current, bottom: preview)
require("vertical-layout"):setup({
	threshold = 100,
	top_pct = 30,
})

-- Inherit [filetype] row color for all icons (matches eza — preserves all Nerd Font glyphs without hardcoded rainbow colors)
function Entity:icon()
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

require("repo-status"):setup({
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

-- Sync bat.yazi syntax highlighting theme with set-theme (written by render-theme.py)
local _bat_candidates = {}
local _appdata = os.getenv("APPDATA")
if _appdata and _appdata ~= "" then
	table.insert(_bat_candidates, _appdata .. "\\yazi\\config\\bat-theme.lua")
end
local _home = os.getenv("HOME") or os.getenv("USERPROFILE")
if _home and _home ~= "" then
	table.insert(_bat_candidates, _home .. "/.config/yazi/bat-theme.lua")
end
local _bat_opts = { style = "numbers,changes" }
for _, _p in ipairs(_bat_candidates) do
	local ok, bat_theme = pcall(dofile, _p)
	if ok and type(bat_theme) == "string" and bat_theme ~= "" then
		_bat_opts.theme = bat_theme
		break
	end
end
require("bat"):setup(_bat_opts)

-- Starship 1-line header derived from the active Starship template by render-theme.py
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
