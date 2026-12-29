local _, NS = ...
local SC = NS.SC

-- Attuned Stats: how many items are attuned on the account and on this character, then the stats attuned items
-- give, totaled for this character beside each part (Misc, its armor type, Weapon) and what's attuned but inactive.
-- Replaces the window the game opens with OpenAttuneSummary.
local AttunedUI = {}
SC.AttunedUI = AttunedUI

local S = SC.Style
local C = S.colors
local Attuned = SC.Attuned
local FORGES = SC.Attune.FORGES
local PAD, GAP, CONTROL_H = S.PAD, S.GAP, S.CONTROL_H
-- the least the counts' label column takes
local COUNT_ROW_H, LABEL_W = 18, 90

local panel, tbl, cols, state
local KEYS = { "total", "misc", "armor", "weapon", "inactive" }
local counts = {}

local function commas(n)
	local text = tostring(n)
	local k
	repeat text, k = text:gsub("^(%d+)(%d%d%d)", "%1,%2") until k == 0
	return text
end

local function valueText(v, muted)
	local text, color = "", C.muted
	if v and v ~= 0 then
		-- the game keeps fractions; below 1 a whole number would read as a zero
		local size = math.abs(v)
		local shown = size < 1 and ("%.1f"):format(math.max(0.1, math.floor(size * 10) / 10)) or commas(math.floor(size))
		text = (v > 0 and "+" or "-") .. shown
		color = muted and C.disabled or v > 0 and C.good or C.bad
	end
	return text, color
end

local COLUMNS = {
	{ key = "stat", label = "Stat", width = 156 },
	{ key = "total", label = "Total", width = 110, defaultDesc = true,
		tooltip = "What this character gets: Misc, its armor type and Weapon added up." },
	{ key = "misc", label = "Misc", width = 106, defaultDesc = true,
		tooltip = "Jewelry, cloaks and other gear any class can wear." },
	{ key = "armor", label = "Armor", width = 106, defaultDesc = true,
		tooltip = "Armor of this character's type." },
	{ key = "weapon", label = "Weapon", width = 106, defaultDesc = true },
	{ key = "inactive", label = "Inactive", width = 118, defaultDesc = true,
		tooltip = "Attuned gear this character can't use, so it adds nothing here." },
}

local function cell(row, key)
	if key == "stat" then return row.name, C.text end
	local col = cols[key]
	local text, color = valueText(col and col.stats[row.stat], key == "inactive")
	if key == "total" and text ~= "" then color = C.heading end
	return text, color
end

local function sortRows(rows)
	local key, desc = state.sort, state.desc
	table.sort(rows, function(a, b)
		if a.group ~= b.group then return a.group < b.group end
		local va, vb
		if key == "stat" or not cols[key] then
			va, vb = a.order, b.order
		else
			va, vb = cols[key].stats[a.stat] or 0, cols[key].stats[b.stat] or 0
		end
		if va == vb then return a.order < b.order end
		if desc then return va > vb end
		return va < vb
	end)
end

local function ago(t)
	local secs = time() - t
	if secs < 60 then return "Just Now" end
	if secs < 3600 then return ("%d Min Ago"):format(secs / 60) end
	return ("%d Hr Ago"):format(secs / 3600)
end

-- The Account and This Character rows: attuned, then each forge level in its color, by its initials when small.
local SHORT_FORGES = { [0] = "All", "TF", "WF", "LF" }

local function refreshCounts()
	local names = panel.class == "small" and SHORT_FORGES or FORGES
	for r, scope in ipairs(Attuned.SCOPES) do
		Attuned.Count(scope.flags, counts)
		for c, fs in ipairs(panel.counts[r]) do
			fs:SetText(commas(counts[c]) .. " " .. S.Hex(c == 1 and C.good or C.forge[c - 1], names[c - 1]))
		end
	end
end

-- The columns a narrow table leaves out are in the row's tooltip.
local function tooltip(tt, row)
	if row.stat then
		tt:AddLine(row.name, 1, 1, 1)
		for _, col in ipairs(COLUMNS) do
			if col.key ~= "stat" then
				local text, color = cell(row, col.key)
				if text ~= "" then tt:AddDoubleLine(col.label, text, 0.8, 0.8, 0.8, color[1], color[2], color[3]) end
			end
		end
	end
end

local function refresh()
	local rows
	if panel.counts then refreshCounts() end
	cols, rows = Attuned.Read()
	for _, key in ipairs(KEYS) do
		local col = cols[key]
		tbl:SetColumnLabel(key, col.count > 0 and ("%s (%s)"):format(col.label, commas(col.count)) or col.label)
	end
	sortRows(rows)
	local shown, group = {}, nil
	for _, row in ipairs(rows) do
		if row.group ~= group then
			group = row.group
			shown[#shown + 1] = { header = true, label = Attuned.GROUPS[group].label }
		end
		shown[#shown + 1] = row
	end
	tbl:SetItems(shown, Attuned.HasData() and "No Attuned Stats Yet"
		or "Click Load Stats to Get Your Attuned Stats From the Server", true)
	panel.status:SetText(Attuned.receivedAt and ("Updated " .. ago(Attuned.receivedAt))
		or Attuned.HasData() and "" or S.Hex(C.muted, "Not Loaded"))
	panel.load:SetText(Attuned.HasData() and "Refresh" or "Load Stats")
end

-- Spreads the counts over the width; the label column takes what's spare.
local function fitCounts(width)
	local inner = width - 2 * PAD
	local cellW = math.min(math.floor(inner / 5), math.floor((inner - LABEL_W) / 4))
	local labelW = inner - 4 * cellW
	for r, cells in ipairs(panel.counts) do
		for c, fs in ipairs(cells) do
			fs:SetPoint("LEFT", panel, "TOPLEFT", PAD + labelW + (c - 1) * cellW, -PAD - (r - 0.5) * COUNT_ROW_H)
			fs:SetWidth(cellW)
		end
	end
end

local function create(parent, width, height)
	SC.db.attuned = SC.db.attuned or {}
	state = SC.db.attuned
	state.sort = state.sort or "stat"
	panel = CreateFrame("Frame", nil, parent)

	-- a look-alike the secure button covers; it's what shows while in combat, when it can't be clicked
	panel.load = S.Button(panel, "Load Stats", "primary", 100, function()
		panel.status:SetText(S.Hex(C.bad, "Can't Ask in Combat"))
	end, "Ask the server for your attuned stats (casts View Attuned Items).")
	panel.load:SetPoint("BOTTOMRIGHT", -PAD, PAD)
	SC.SecureCast.Overlay(panel.load, { name = "SynastriaCompanionAttunedLoad",
		spell = function() return Attuned.SPELL end,
		onClick = function() panel.status:SetText(S.Hex(C.muted, "Asking the Server...")) end })

	local top = -PAD
	if Attuned.CanCount() then
		-- a label column, then attuned and the three forge levels (placed by fitCounts)
		panel.counts = {}
		for r, scope in ipairs(Attuned.SCOPES) do
			local y = top - (r - 0.5) * COUNT_ROW_H
			local label = S.Text(panel, "small", C.muted)
			label:SetPoint("LEFT", panel, "TOPLEFT", PAD, y)
			label:SetText(scope.label)
			local cells = {}
			for c = 1, 4 do cells[c] = S.Text(panel, "small") end
			panel.counts[r] = cells
		end
		top = top - #Attuned.SCOPES * COUNT_ROW_H - GAP
	end
	local footerH = PAD + CONTROL_H + PAD
	tbl = SC.Table.New(panel, "SynastriaCompanionAttunedTable", width - 2 * PAD, height + top - footerH, {
		columns = COLUMNS, rowH = 20, cell = cell,
		header = function(row) return row.header and row.label end,
		onSort = function(key, desc)
			state.sort, state.desc = key, desc
			refresh()
		end,
	})
	tbl.frame:SetPoint("TOPLEFT", PAD, top)
	tbl:SetSort(state.sort, state.desc)
	panel.table = tbl

	panel.status = S.Text(panel, "small")
	panel.status:SetPoint("LEFT", panel, "BOTTOMLEFT", PAD, PAD + CONTROL_H / 2)
	panel.hint = S.Text(panel, "small", C.muted)
	panel.hint:SetPoint("RIGHT", panel.load, "LEFT", -PAD, 0)
	panel.hint:SetText("Hover a Column for What It Counts")

	function panel.fit(w, h)
		local class = SC.Window.WidthClass(w)
		if class ~= panel.class then
			panel.class = class
			SC.Window.FitColumns(tbl, class, { "inactive" }, { "misc", "armor", "weapon" })
			tbl.tooltip = class ~= "large" and tooltip or nil
			if class == "small" then panel.hint:Hide() else panel.hint:Show() end
			if panel.counts then refreshCounts() end
		end
		if panel.counts then fitCounts(w) end
		tbl:SetSize(w - 2 * PAD, h + top - footerH)
	end
	panel.fit(width, height)

	Attuned.onChange = function()
		if panel:IsVisible() then refresh() end
	end
	return panel
end

local function show()
	refresh()
end

SC.Window.AddScreen({
	key = "attuned",
	label = "Attuned Stats",
	iconSpell = Attuned.SPELL,
	spell = Attuned.SPELL,
	needsSpell = function() return not Attuned.HasData() end,
	create = create,
	show = show,
	hook = {
		open = "OpenAttuneSummary", close = "CloseAttuneSummary", frame = "ItemAttuneFrame",
		-- the server calls these once it has sent the stats
		extra = {
			OpenAttuneSummary = function()
				SC.Window.Open("attuned")
				Attuned.Received()
			end,
			UpdateAttuneSummary = function() Attuned.Received() end,
		},
	},
})
