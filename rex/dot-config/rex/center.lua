-- center_toggle: like no-neck-pain. Pads the active window's tiled layout with
-- side panes so content sits centered on the Rex window (sidebar included) at
-- WIDTH of it. Each pad is a normal shell that starts a viewer; quit the
-- viewer (q) and the pad is yours. Toggling off closes only pads still
-- showing their viewer.

local focused_dir = require("files").focused_dir

local WIDTH = 0.6
local LABEL = "pad"
local terminal = "com.superlogical.terminal"
-- Windows narrower than this (points) get only the left pad, at SMALL_LEFT of the tab.
local SMALL = 2560
local SMALL_LEFT = 0.35
-- gh dash gets at least this much of the tab, even if the center drifts right.
local MIN_LEFT = 0.18
-- procs: foreground process names that mean the viewer is still running.
local SIDES = {
	before = { cmd = "gh dash", procs = { gh = true, ["gh-dash"] = true } },
	after = { cmd = "btop", procs = { btop = true } },
}
-- btop refuses to draw below 80 columns; the rest is what the pane's own padding takes.
local BTOP_COLS = 80 + 4
-- The center keeps at least this much of the tab. If btop can't fit beside that, it isn't opened.
local MIN_CENTER = 0.4

-- Front Rex window's width, and the sidebar's state from Rex's saved UI state.
local GEOMETRY_JS = [[
ObjC.import("CoreGraphics")
const d = $.NSUserDefaults.alloc.initWithSuiteName("com.superlogical.rex")
const collapsed = d.boolForKey("Workspace.sidebarCollapsed")
const pos = ObjC.unwrap(d.stringForKey("Workspace.sidebarPosition")) || "left"
const l = ObjC.castRefToObject($.CGWindowListCopyWindowInfo($.kCGWindowListOptionOnScreenOnly | $.kCGWindowListExcludeDesktopElements, 0))
let w = 0
for (let i = 0; i < l.count; i++) {
  const o = l.objectAtIndex(i)
  const b = o.objectForKey("kCGWindowBounds")
  if (ObjC.unwrap(o.objectForKey("kCGWindowOwnerName")) === "Rex" && ObjC.unwrap(o.objectForKey("kCGWindowLayer")) === 0 && ObjC.unwrap(b.objectForKey("Width")) > 600) {
    w = ObjC.unwrap(b.objectForKey("Width"))
    break
  }
}
`${w} ${collapsed} ${pos}`
]]

-- The tab's width in columns and pixels, scaled up from the first terminal that knows its size.
local function tab_size(node)
	if node.split then
		local cols, px = tab_size(node.split.before)
		if cols then
			return cols, px
		end
		return tab_size(node.split.after)
	end
	local ok, size = pcall(rex.block.call, terminal, "size", { block_id = node.block_id })
	if ok and size and (size.columns or 0) > 0 then
		local cols = size.columns / node.rect[3]
		return cols, cols * (size.cell_width_px or 0)
	end
end

-- Window width, sidebar width (both in points) and sidebar position.
local function geometry(tab_px)
	local r = rex.exec({ "osascript", "-l", "JavaScript", "-e", GEOMETRY_JS })
	local w, collapsed, pos = (r and r.ok and r.stdout or ""):match("(%S+) (%S+) (%S+)")
	w = tonumber(w) or 0
	if w <= 0 then
		return nil
	end
	-- Rex doesn't save the sidebar's width: it's what the tab leaves of the window.
	-- Wider than the window means Retina pixels, two per point.
	local side = 0
	if collapsed == "false" and (tab_px or 0) > 0 then
		side = math.max(0, w - (tab_px > w and tab_px / 2 or tab_px))
	end
	return w, side, pos
end

-- Pad fractions of the layout, so the center spans WIDTH of the whole window.
local function pad_fractions(w, side, pos)
	local half = w * (1 - WIDTH) / 2
	local left, right = half, half
	if pos == "right" then
		right = right - side
	else
		left = left - side
	end
	local content = w - side
	return math.max(left / content, MIN_LEFT), math.max(right / content, 0.02)
end

local PROCS = {}
for _, s in pairs(SIDES) do
	for name in pairs(s.procs) do
		PROCS[name] = true
	end
end

-- The tiled layer of the tab holding block_id, or of the active tab.
local function tiled_layer(block_id)
	local v = rex.session.view({})
	for _, w in ipairs(v.windows or {}) do
		local tiled, here
		for _, l in ipairs(w.layers or {}) do
			if l.kind == "tiled" then
				tiled = l
			end
			for _, b in ipairs(l.blocks or {}) do
				here = here or b.block_id == block_id
			end
		end
		if here or (block_id == nil and w.window_id == v.active_window_id) then
			return tiled
		end
	end
end

local function viewer_running(block_id)
	local ok, p = pcall(rex.block.call, terminal, "process", { block_id = block_id })
	return not ok or p.foreground == nil or PROCS[p.foreground.name] == true
end

local function add_pad(anchor, side, ratio, cwd)
	local node = rex.layout.block({ flavor = terminal .. ".shell", options = { cwd = cwd } })
	node.block.label = LABEL
	local r, err = rex.session.new_split({
		anchor_id = anchor,
		direction = "horizontal",
		side = side,
		ratio = ratio,
		layout = node,
	})
	if err then
		error(err, 0)
	end
	local id = r.block_ids[1]
	rex.block.call(terminal, "write", { block_id = id, data = SIDES[side].cmd .. "\r" })
	return id
end

local function resize(before, after, ratio)
	rex.session.resize_pane({
		direction = "horizontal",
		before_block_id = before,
		after_block_id = after,
		ratio = ratio,
	})
end

rex.action({
	name = "center_toggle",
	title = "Toggle Centered Layout",
	category = "Panes",
	run = function(ctx, args)
		local layer = tiled_layer(ctx.block_id)
		if not layer then
			return
		end

		local pads = {}
		for _, b in ipairs(layer.blocks or {}) do
			if b.label == LABEL then
				table.insert(pads, b.block_id)
			end
		end
		if #pads > 0 then
			for _, id in ipairs(pads) do
				if viewer_running(id) then
					rex.call("block.close", { session_id = ctx.session_id, block_id = id })
				else
					rex.session.set_block_label({ block_id = id, label = "shell" })
				end
			end
			return
		end

		local cols, tab_px = tab_size(layer.layout)
		local w, side, pos = geometry(tab_px)
		local small = w ~= nil and w < SMALL
		local l, r
		if small then
			l = SMALL_LEFT
		elseif w then
			l, r = pad_fractions(w, side, pos)
		else
			l = (1 - WIDTH) / 2
			r = l
		end
		if r then
			r = cols and math.max(r, BTOP_COLS / cols)
			if r and 1 - l - r < MIN_CENTER then
				r = nil
			end
		end

		local root = layer.layout.split and layer.layout.split.split_id or layer.layout.block_id
		local inner = layer.blocks[1].block_id
		local cwd = focused_dir(ctx)
		local lp = add_pad(root, "before", l, cwd)
		local rp = r and add_pad(root, "after", (1 - l - r) / (1 - l), cwd)

		-- ponytail: Rex's autobalance setting evens splits after they open; wait, then reassert.
		rex.exec({ "sleep", "0.3" })
		resize(lp, inner, l)
		if rp then
			resize(inner, rp, (1 - l - r) / (1 - l))
		end
	end,
})

rex.bind("cmd+shift+d", "center_toggle")
