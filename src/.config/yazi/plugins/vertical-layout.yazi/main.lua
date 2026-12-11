--- @since 26.8.15
--- @sync entry
-- Responsive vertical/horizontal pane layout for Yazi.
-- Auto-switches to vertical (top: parent | current, bottom: full-width preview)
-- when terminal width < threshold, with manual toggle via `plugin vertical-layout`.

local function _is_vertical(st, width)
	if st.mode == "vertical" then
		return true
	elseif st.mode == "horizontal" then
		return false
	end
	return width < (st.threshold or 100)
end

local function _make_border(area, style)
	local b = ui.Border(ui.Edge.ALL):area(area):style(style)
	if th.input and th.input.border_set then
		return b:set("rounded")
	end
	return b:type(ui.Border.ROUNDED)
end

local function setup(st, opts)
	opts = opts or {}
	st.threshold = opts.threshold or 100
	st.top_pct = opts.top_pct or 30
	st.mode = opts.mode or "auto" -- "auto" | "vertical" | "horizontal"

	local old_layout = Tab.layout
	Tab.layout = function(self)
		st.last_width = self._area.w
		local vertical = _is_vertical(st, self._area.w)
		self._vertical_active = vertical
		if not vertical then
			return old_layout(self)
		end

		local r = rt.mgr.ratio
		local top_pct = st.top_pct
		local bot_pct = 100 - top_pct

		-- Honor toggle-pane.yazi min/max preview states (ratio indices: 1=parent, 2=current, 3=preview)
		if r[3] == 0 then
			top_pct, bot_pct = 100, 0
		elseif r[3] >= 9999 then
			top_pct, bot_pct = 0, 100
		end

		local rows = ui.Layout()
			:direction(ui.Layout.VERTICAL)
			:constraints({
				ui.Constraint.Percentage(top_pct),
				ui.Constraint.Percentage(bot_pct),
			})
			:split(self._area)

		local p_ratio = math.max(0, r[1] or 1)
		local c_ratio = math.max(1, r[2] or 3)
		local sum = p_ratio + c_ratio
		local cols = ui.Layout()
			:direction(ui.Layout.HORIZONTAL)
			:constraints({
				ui.Constraint.Ratio(p_ratio, sum),
				ui.Constraint.Ratio(c_ratio, sum),
			})
			:split(rows[1])

		self._chunks = { cols[1], cols[2], rows[2] }
	end

	-- Extend full-border.yazi in vertical mode so parent (c[1]) also gets a bottom divider
	local old_build = Tab.build
	Tab.build = function(self, ...)
		if self._vertical_active and self._chunks then
			local c1 = self._chunks[1]
			if c1 and c1.w > 0 and c1.h > 0 then
				local style = th.mgr.border_style
				self._base = ya.list_merge(self._base or {}, {
					_make_border(c1, style),
				})
			end
		end
		return old_build(self, ...)
	end
end

local function entry(st)
	local w = st.last_width or 120
	local currently_vertical = _is_vertical(st, w)
	st.mode = currently_vertical and "horizontal" or "vertical"
	ya.emit("app:resize", {})
	ya.notify({
		title = "Layout",
		content = "Switched to " .. st.mode .. " layout",
		timeout = 2,
		level = "info",
	})
end

return { setup = setup, entry = entry }
