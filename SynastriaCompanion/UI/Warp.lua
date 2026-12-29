local _, NS = ...
local SC = NS.SC

-- Warp: every warp on the game's world map and in a searchable list with favorites, and a button on the world map that
-- warps to the zone it shows. Replaces the window the game opens with OpenWarp. Its buttons are ordinary ones, since
-- warping is a server call and no spell cast, so all of it works in combat.
local WarpUI = {}
SC.WarpUI = WarpUI

local S = SC.Style
local C = S.colors
local Warp = SC.Warp
local PAD, GAP, CONTROL_H = S.PAD, S.GAP, S.CONTROL_H

local LIST_W = 240
local MESSAGE_TIME, CHECK_TIME = 3, 1
-- the map art: 4 x 3 tiles of 256, of which the map covers 1002 x 668
local ART_W, ART_H, ART_TILE = 1002, 668, 256
-- where the Outland map sits on the world map (left, top, width and height as fractions), in the sea between the
-- continents
local OUTLAND_X, OUTLAND_Y, OUTLAND_SIZE = 0.335, 0.40, 0.33
-- an icon's size as a fraction of the map's width, and its limits
local ICON_SIZE, ICON_MIN, ICON_MAX = 0.0225, 12, 20
local FADED = 0.2

local panel, tbl
local search = ""

-- Learned, mastered and attuned in the game's uncommon, rare and epic colors, and unlearned in its poor gray. The
-- theme's disabled color is a see-through white, which color codes and tooltips would show as plain white.
local function stateColor(state)
	return S.QualityColor(state == Warp.UNLEARNED and 0 or state + 1)
end

local function iconOf(warp)
	return (select(3, GetSpellInfo(warp.icon)))
end

local function paintStatus()
	local counts, canMark = Warp.Counts()
	local parts = {}
	for _, state in ipairs({ Warp.LEARNED, Warp.MASTERED, Warp.ATTUNED, Warp.UNLEARNED }) do
		parts[#parts + 1] = S.Hex(stateColor(state), ("%d %s"):format(counts[state], Warp.STATES[state]))
	end
	panel.status:SetText(table.concat(parts, "   "))
	if canMark then panel.mark:Enable() else panel.mark:Disable() end
end

local function paintIcon(b)
	local state = Warp.State(b.warp.index)
	b.state = state
	b.border:SetVertexColor(unpack(stateColor(state)))
	b.icon:SetDesaturated(state == Warp.UNLEARNED)
	b.icon:SetVertexColor(unpack(state == Warp.UNLEARNED and { 0.5, 0.5, 0.5 } or { 1, 1, 1 }))
	if Warp.IsFavorite(b.warp.index) then b.star:Show() else b.star:Hide() end
	b:SetAlpha(Warp.Matches(b.warp, search) and 1 or FADED)
end

local function refresh(keepScroll)
	if #panel.icons == 0 then panel.placeIcons() end
	for _, b in ipairs(panel.icons) do paintIcon(b) end
	tbl:SetItems(Warp.Rows(search), "No Warps Match", keepScroll)
	panel.mapButton:SetChecked(SC.db.warp.mapButton)
	if not panel.messageUntil then paintStatus() end
end

local function message(text)
	panel.status:SetText(S.Hex(C.muted, text))
	panel.messageUntil = GetTime() + MESSAGE_TIME
end

local function tooltip(tt, warp)
	local state = Warp.State(warp.index)
	local color = stateColor(state)
	tt:AddLine(warp.name, 1, 1, 1)
	tt:AddLine(Warp.STATES[state], color[1], color[2], color[3])
	if state == Warp.UNLEARNED then
		tt:AddLine("Learn this warp in the world to use it.", nil, nil, nil, true)
	else
		tt:AddLine(("%.1f sec cast"):format(Warp.CastTime()), 1, 1, 1)
		tt:AddLine("Click: Warp", unpack(C.heading))
	end
	tt:AddLine(Warp.IsFavorite(warp.index) and "Right-Click: Remove from Favorites" or "Right-Click: Add to Favorites",
		unpack(C.heading))
end

local function onClick(warp, button)
	if button == "RightButton" then
		Warp.ToggleFavorite(warp.index)
		refresh(true)
	elseif Warp.Go(warp.index) then
		SC.Window.Close("warp")
	else
		message("You Haven't Learned " .. warp.name)
	end
end

-- Draws a map's art over the frame, with its tiles' edges on whole units so they meet.
local function drawMap(frame, file, width, height)
	local function edge(i, art, size)
		return math.floor(math.min(i * ART_TILE, art) / art * size + 0.5)
	end
	for i = 0, 11 do
		local col, row = i % 4, math.floor(i / 4)
		local left, right = edge(col, ART_W, width), edge(col + 1, ART_W, width)
		local top, bottom = edge(row, ART_H, height), edge(row + 1, ART_H, height)
		local tile = frame:CreateTexture(nil, "ARTWORK")
		tile:SetTexture(("Interface\\WorldMap\\%s\\%s%d"):format(file, file, i + 1))
		tile:SetTexCoord(0, math.min(1, ART_W / ART_TILE - col), 0, math.min(1, ART_H / ART_TILE - row))
		tile:SetPoint("TOPLEFT", left, -top)
		tile:SetSize(right - left, bottom - top)
	end
end

local function createIcon(parent, warp, spot, width, height, size)
	local b = CreateFrame("Button", nil, parent)
	b.warp = warp
	b:SetSize(size, size)
	b:SetPoint("CENTER", parent, "TOPLEFT", spot[1] * width, -spot[2] * height)
	b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
	b.border = S.Solid(b, "BACKGROUND", { 1, 1, 1, 1 })
	b.border:SetAllPoints()
	b.icon = b:CreateTexture(nil, "ARTWORK")
	b.icon:SetPoint("TOPLEFT", 2, -2)
	b.icon:SetPoint("BOTTOMRIGHT", -2, 2)
	b.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
	b.icon:SetTexture(iconOf(warp))
	b.star = b:CreateTexture(nil, "OVERLAY")
	b.star:SetTexture("Interface\\TargetingFrame\\UI-RaidTargetingIcon_1")
	b.star:SetSize(size * 0.6, size * 0.6)
	b.star:SetPoint("CENTER", b, "TOPRIGHT", -1, -1)
	local glow = b:CreateTexture(nil, "HIGHLIGHT")
	glow:SetTexture("Interface\\Buttons\\ButtonHilight-Square")
	glow:SetBlendMode("ADD")
	glow:SetAllPoints()
	b:SetScript("OnClick", function(_, button) onClick(warp, button) end)
	b:SetScript("OnEnter", function()
		GameTooltip:SetOwner(b, "ANCHOR_RIGHT")
		tooltip(GameTooltip, warp)
		GameTooltip:Show()
	end)
	b:SetScript("OnLeave", function() GameTooltip:Hide() end)
	panel.icons[#panel.icons + 1] = b
end

local function createMap(width, height)
	local inset = 1 + S.metrics.wellInset
	local well = CreateFrame("Frame", nil, panel)
	S.Well(well)
	-- the biggest map of the art's shape that fits
	local mapW = math.floor(math.min(width - 2 * inset, (height - 2 * inset) * ART_W / ART_H))
	local mapH = math.floor(mapW * ART_H / ART_W)
	well:SetSize(mapW + 2 * inset, mapH + 2 * inset)
	local map = CreateFrame("Frame", nil, well)
	map:SetPoint("TOPLEFT", inset, -inset)
	map:SetSize(mapW, mapH)
	drawMap(map, "World", mapW, mapH)

	local outW, outH = math.floor(mapW * OUTLAND_SIZE), math.floor(mapH * OUTLAND_SIZE)
	local outland = CreateFrame("Frame", nil, map)
	outland:SetPoint("TOPLEFT", math.floor(mapW * OUTLAND_X), -math.floor(mapH * OUTLAND_Y))
	outland:SetSize(outW, outH)
	local border = S.Solid(outland, "BACKGROUND", C.border)
	border:SetPoint("TOPLEFT", -1, 1)
	border:SetPoint("BOTTOMRIGHT", 1, -1)
	drawMap(outland, "Expansion01", outW, outH)

	-- called when the warps are known, which can be after the screen is made
	function panel.placeIcons()
		local size = math.max(ICON_MIN, math.min(ICON_MAX, math.floor(mapW * ICON_SIZE + 0.5)))
		for _, warp in ipairs(Warp.All()) do
			local spot, outlandSpot = NS.WarpSpots.world[warp.index], NS.WarpSpots.outland[warp.index]
			if spot then
				createIcon(map, warp, spot, mapW, mapH, size)
			elseif outlandSpot then
				createIcon(outland, warp, outlandSpot, outW, outH, size)
			end
		end
	end
	return well
end

local function cell(row, key)
	local state = Warp.State(row.warp.index)
	if key == "name" then return row.warp.name, state == Warp.UNLEARNED and C.disabled or C.text end
	return Warp.STATES[state], state == Warp.UNLEARNED and C.disabled or stateColor(state)
end

local function createFooter()
	panel.mark = S.Button(panel, "Mark", "secondary", 80, function()
		Warp.Mark()
		SC.Window.Close("warp")
	end, "Make where you stand the spot this zone's warp takes you to. It only works in a zone whose warp you've mastered.")
	panel.mark:SetPoint("BOTTOMRIGHT", -PAD, PAD)
	local label = S.Text(panel, "small")
	label:SetPoint("RIGHT", panel.mark, "LEFT", -PAD, 0)
	label:SetText("World Map Button")
	panel.mapButton = S.Check(panel, nil, function(box)
		SC.db.warp.mapButton = not SC.db.warp.mapButton
		box:SetChecked(SC.db.warp.mapButton)
		WarpUI.UpdateMapButton()
	end)
	panel.mapButton:SetPoint("RIGHT", label, "LEFT", -6, 0)
	panel.mapButton.tooltipText = "Show a button on the world map that warps to the zone it shows, or out of the dungeon "
		.. "you're in. ScootsWarpMap has one too, so this one stays hidden while that addon is on."
	panel.status = S.Text(panel, "small")
	panel.status:SetPoint("LEFT", panel, "BOTTOMLEFT", PAD, PAD + CONTROL_H / 2)
end

-- Learning a warp fires no event, so while the screen is open it looks for one once a second. The list of warps can
-- also come in after the screen opens.
local function changed()
	local found = #panel.icons == 0 and TPortData ~= nil
	for _, b in ipairs(panel.icons) do
		found = found or b.state ~= Warp.State(b.warp.index)
	end
	return found
end

local function create(parent, width, height)
	panel = CreateFrame("Frame", nil, parent)
	panel.icons = {}
	local footerH = PAD + CONTROL_H + PAD
	local top = -PAD - CONTROL_H - GAP

	panel.search = S.Input(panel, "SynastriaCompanionWarpSearch", LIST_W, "Search Warps", 40)
	panel.search:SetPoint("TOPLEFT", PAD, -PAD)
	panel.search:HookScript("OnTextChanged", function(self, user)
		if user then
			search = self:GetText()
			refresh()
		end
	end)
	panel.search:SetScript("OnEnterPressed", panel.search.ClearFocus)

	tbl = SC.Table.New(panel, "SynastriaCompanionWarpTable", LIST_W, height + top - footerH, {
		columns = { { key = "name", label = "Zone", width = 150, stretch = true, sortable = false },
			{ key = "state", label = "Warp", width = 76, sortable = false } },
		rowH = 20, icons = true, stickyHeaders = true, cell = cell,
		icon = function(row) return row.warp and iconOf(row.warp) end,
		header = function(row) return row.header end,
		tooltip = function(tt, row) tooltip(tt, row.warp) end,
		onClick = function(row, button) onClick(row.warp, button) end,
	})
	tbl.frame:SetPoint("TOPLEFT", PAD, top)
	panel.table = tbl

	panel.map = createMap(width - 2 * PAD - LIST_W - GAP, height - PAD - footerH)
	panel.map:SetPoint("TOPLEFT", PAD + LIST_W + GAP, -PAD)
	createFooter()

	local nextCheck = 0
	panel:SetScript("OnUpdate", function()
		local now = GetTime()
		if panel.messageUntil and now >= panel.messageUntil then
			panel.messageUntil = nil
			paintStatus()
		end
		if now >= nextCheck then
			nextCheck = now + CHECK_TIME
			if changed() then refresh(true) end
		end
	end)
	WarpUI.panel = panel
	return panel
end

local function show()
	search = ""
	panel.search:SetText("")
	panel.messageUntil = nil
	refresh()
end

SC.Window.AddScreen({
	key = "warp",
	label = "Warp",
	-- Warp
	iconSpell = 80564,
	-- the map at this width leaves an icon's room between the closest zones
	size = { 1230, 630 },
	create = create,
	show = show,
	hook = { open = "OpenWarp", frame = "TPortFrame" },
})

-------------------------------------------------------------------------------- the world map's button

local mapButton

local function createMapButton()
	local b = S.Button(WorldMapButton, "Warp", "primary", 70, function()
		if Warp.Go(mapButton.warp.index) and not InCombatLockdown() then HideUIPanel(WorldMapFrame) end
	end)
	b:HookScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
		GameTooltip:AddLine(self.warp.name, 1, 1, 1)
		GameTooltip:AddLine(Warp.STATES[Warp.State(self.warp.index)])
		GameTooltip:Show()
	end)
	-- the top left corner by the left edge's middle: map addons take what's anchored to the map's own top left for a
	-- marker and move it with the map
	b:SetPoint("TOPLEFT", WorldMapButton, "LEFT", 6, WorldMapButton:GetHeight() / 2 - 6)
	return b
end

function WarpUI.UpdateMapButton()
	local wanted = SC.db ~= nil and SC.db.warp.mapButton and WorldMapFrame:IsShown() and not IsAddOnLoaded("ScootsWarpMap")
	local warp = wanted and Warp.ForWorldMap()
	if warp and Warp.State(warp.index) ~= Warp.UNLEARNED then
		mapButton = mapButton or createMapButton()
		WarpUI.mapButton = mapButton
		if mapButton.warp ~= warp then
			mapButton.warp = warp
			mapButton:SetLabel("Warp to " .. warp.name)
		end
		mapButton:Show()
	elseif mapButton then
		mapButton:Hide()
	end
end

SC:On("WORLD_MAP_UPDATE", WarpUI.UpdateMapButton)
