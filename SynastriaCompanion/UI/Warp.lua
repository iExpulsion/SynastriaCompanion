local _, NS = ...
local SC = NS.SC

-- Warp: a board with every warp by name under its continent and the favorites above it, and a button on the world map
-- that warps to the zone it shows. Replaces the window the game opens with OpenWarp. Its buttons are ordinary ones,
-- since warping is a server call and no spell cast, so all of it works in combat.
local WarpUI = {}
SC.WarpUI = WarpUI

local S = SC.Style
local C = S.colors
local Warp = SC.Warp
local PAD, GAP, CONTROL_H = S.PAD, S.GAP, S.CONTROL_H

local SEARCH_W, MENU_W, COUNTS_H = 240, 70, 14
-- the board's scroll bar and its gap
local BAR_W = 14
local MESSAGE_TIME, CHECK_TIME = 3, 1
-- the tallest column, Outland over Northrend, fits the default window with two lines of favorites at this height
local ROW_H, HEADER_H, GROUP_GAP = 19, 20, 8
local ICON, ICON_GAP = 16, 5
local CHIP_H, CHIP_GAP, CHIP_LINES, STAR = 22, 6, 2, 12
local FADED = 0.2
local HINT = "Click: Warp   |   Right-Click: Favorite"
local STAR_TEXTURE = "Interface\\TargetingFrame\\UI-RaidTargetingIcon_1"

local panel
local search = ""

-- Learned, mastered and attuned in the game's uncommon, rare and epic colors, and unlearned in its poor gray. The
-- theme's disabled color is a see-through white, which color codes and tooltips would show as plain white.
local function stateColor(state)
	return S.QualityColor(state == Warp.UNLEARNED and 0 or state + 1)
end

local function nameColor(state)
	return state == Warp.UNLEARNED and stateColor(state) or C.text
end

local function paintCounts()
	local counts, canMark = Warp.Counts()
	local parts = {}
	for _, state in ipairs({ Warp.UNLEARNED, Warp.LEARNED, Warp.MASTERED, Warp.ATTUNED }) do
		parts[#parts + 1] = S.Hex(stateColor(state), ("%d %s"):format(counts[state], Warp.STATES[state]))
	end
	panel.counts:SetText(table.concat(parts, "   "))
	if canMark then panel.mark:Enable() else panel.mark:Disable() end
end

local function paintStatus()
	local found = search == ""
	for _, b in ipairs(panel.entries) do found = found or Warp.Matches(b.warp, search) end
	panel.status:SetText(S.Hex(C.muted, found and HINT or "No Warps Match"))
end

local function paintEntry(b)
	local state = Warp.State(b.warp.index)
	b.state = state
	b.border:SetVertexColor(unpack(stateColor(state)))
	b.icon:SetDesaturated(state == Warp.UNLEARNED)
	b.icon:SetVertexColor(unpack(state == Warp.UNLEARNED and { 0.5, 0.5, 0.5 } or { 1, 1, 1 }))
	b.label:SetTextColor(unpack(nameColor(state)))
	b:SetAlpha(Warp.Matches(b.warp, search) and 1 or FADED)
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

local refresh

local function onClick(self, button)
	local warp = self.warp
	if button == "RightButton" then
		Warp.ToggleFavorite(warp.index)
		GameTooltip:Hide()
		refresh()
	elseif Warp.Go(warp.index) then
		SC.Window.Close("warp")
	else
		panel.status:SetText(S.Hex(C.muted, "You Haven't Learned " .. warp.name))
		panel.messageUntil = GetTime() + MESSAGE_TIME
	end
end

local function onEnter(self)
	GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
	tooltip(GameTooltip, self.warp)
	GameTooltip:Show()
end

local function hideTooltip()
	GameTooltip:Hide()
end

-- Favorites --------------------------------------------------------------------------------------------------------

local function newChip()
	local b = S.Button(panel, "", "secondary", 80, onClick)
	b:SetHeight(CHIP_H)
	b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
	b:HookScript("OnEnter", onEnter)
	local star = b:CreateTexture(nil, "OVERLAY")
	star:SetTexture(STAR_TEXTURE)
	star:SetSize(STAR, STAR)
	star:SetPoint("LEFT", 6, 0)
	b.label:ClearAllPoints()
	b.label:SetPoint("LEFT", star, "RIGHT", 4, 0)
	return b
end

-- Lays the favorites out after their heading, onto a second line when they need one, which moves the board down.
-- Any that don't fit there are counted at the end; they're on the board anyway.
local function layoutFavorites()
	local left = PAD + S.TextWidth("Favorites") + GAP
	local right = panel.boardW + PAD
	local x, line, shown, hidden = left, 1, 0, 0
	for _, b in ipairs(panel.entries) do
		if Warp.IsFavorite(b.warp.index) then
			local w = 6 + STAR + 4 + S.TextWidth(b.warp.name) + 8
			if hidden == 0 and x + w > right and line < CHIP_LINES then x, line = left, line + 1 end
			local limit = line == CHIP_LINES and right - S.TextWidth("+99 More") - GAP or right
			if hidden == 0 and x + w <= limit then
				shown = shown + 1
				local chip = panel.chips[shown] or newChip()
				panel.chips[shown] = chip
				chip.warp = b.warp
				chip:SetText(S.Hex(nameColor(b.state), b.warp.name))
				chip:SetWidth(w)
				chip:ClearAllPoints()
				chip:SetPoint("TOPLEFT", panel, "TOPLEFT", x, panel.favoritesTop - (line - 1) * (CHIP_H + 4))
				chip:SetAlpha(Warp.Matches(b.warp, search) and 1 or FADED)
				chip:Show()
				x = x + w + CHIP_GAP
			else
				hidden = hidden + 1
			end
		end
	end
	for i = shown + 1, #panel.chips do panel.chips[i]:Hide() end
	panel.more:ClearAllPoints()
	panel.more:SetPoint("LEFT", panel, "TOPLEFT", x, panel.favoritesTop - (line - 1) * (CHIP_H + 4) - CHIP_H / 2)
	panel.more:SetText(shown == 0 and "Right-Click a Warp to Keep It Here" or hidden > 0 and ("+%d More"):format(hidden) or "")
	panel.boardTop = panel.favoritesTop - line * (CHIP_H + 4) - 4
	panel.scroll:SetPoint("TOPLEFT", PAD, panel.boardTop)
end

-- The board --------------------------------------------------------------------------------------------------------

local function createEntry(warp)
	local b = CreateFrame("Button", nil, panel.board)
	b.warp = warp
	b:SetHeight(ROW_H)
	b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
	S.Highlight(b)
	b.border = S.Solid(b, "BORDER", { 1, 1, 1, 1 })
	b.border:SetSize(ICON, ICON)
	b.border:SetPoint("LEFT", 1, 0)
	b.icon = b:CreateTexture(nil, "ARTWORK")
	b.icon:SetPoint("TOPLEFT", b.border, "TOPLEFT", 2, -2)
	b.icon:SetPoint("BOTTOMRIGHT", b.border, "BOTTOMRIGHT", -2, 2)
	b.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
	b.icon:SetTexture((select(3, GetSpellInfo(warp.icon))))
	b.label = S.Text(b, "small")
	b.label:SetPoint("LEFT", b.border, "RIGHT", ICON_GAP, 0)
	b.label:SetPoint("RIGHT")
	b.label:SetText(warp.name)
	b:SetScript("OnClick", onClick)
	b:SetScript("OnEnter", onEnter)
	b:SetScript("OnLeave", hideTooltip)
	panel.entries[#panel.entries + 1] = b
	return b
end

local function createHeader(text)
	local header = CreateFrame("Frame", nil, panel.board)
	header:SetHeight(HEADER_H - 2)
	local label = S.Text(header, "small", C.heading)
	label:SetPoint("LEFT")
	label:SetText(text)
	header.label = label
	S.Rule(header, "BOTTOM")
	return header
end

-- Deals the columns into `count` lanes, each as wide as its widest column: one each in order, then the rest under the
-- shortest lane. Returns the lanes, the width they need and the tallest one's height.
local function dealLanes(columns, count)
	local lanes, width, height = {}, (count - 1) * PAD, 0
	for i, column in ipairs(columns) do
		local lane = lanes[i]
		if i <= count then
			lane = { width = 0, height = 0 }
			lanes[i] = lane
		else
			lane = lanes[1]
			for _, other in ipairs(lanes) do if other.height < lane.height then lane = other end end
		end
		column.top = lane.height
		lane[#lane + 1] = column
		lane.width, lane.height = math.max(lane.width, column.width), lane.height + column.height
	end
	for _, lane in ipairs(lanes) do width, height = width + lane.width, math.max(height, lane.height) end
	return lanes, width, height
end

-- As many lanes as fit the width.
local function fitLanes(columns, room)
	local count = #columns
	local lanes, width, height = dealLanes(columns, count)
	while width > room and count > 1 do
		count = count - 1
		lanes, width, height = dealLanes(columns, count)
	end
	return lanes, width, height
end

-- Places the board under the favorites: its lanes share what's left of the width, and it scrolls when they're too tall.
local function layoutBoard()
	local columns, room = panel.columns, panel.boardW
	local viewH = panel.height + panel.boardTop - PAD / 2 - CONTROL_H - PAD
	panel.scroll:SetSize(room, viewH)
	if #columns > 0 then
		local lanes, used, height = fitLanes(columns, room)
		if height > viewH then
			room = room - BAR_W
			lanes, used, height = fitLanes(columns, room)
		end
		local spare = room - used
		local share = math.floor(spare / #lanes)
		local x = 0
		for i, lane in ipairs(lanes) do
			local width = lane.width + share + (i == 1 and spare - share * #lanes or 0)
			for _, column in ipairs(lane) do
				-- the second half of a split continent needs no name beside the first, only when it's under another column
				column.header.label:SetText(column.top == 0 and column.label or column.continent)
				for _, item in ipairs(column) do
					item:SetPoint("TOPLEFT", x, item.y - column.top)
					item:SetWidth(width)
				end
			end
			x = x + width + PAD
		end
		panel.scroll:SetSize(room, viewH)
		panel.board:SetSize(room, height)
		panel.scroll:UpdateScrollChildRect()
	end
end

-- Draws the board once the game's list of warps is known, which can be after the screen is made.
local function createBoard()
	panel.columns = {}
	local continent = ""
	for i, groups in ipairs(Warp.Columns()) do
		if groups[1].label ~= "" then continent = groups[1].label end
		local column, y = { width = 0, label = groups[1].label, continent = continent }, 0
		local function add(item, height)
			item.y = y
			column[#column + 1] = item
			y = y - height
		end
		for _, group in ipairs(groups) do
			add(createHeader(group.label), HEADER_H)
			for _, warp in ipairs(group) do
				add(createEntry(warp), ROW_H)
				column.width = math.max(column.width, 1 + ICON + ICON_GAP + S.TextWidth(warp.name) + 2)
			end
			y = y - GROUP_GAP
		end
		column.header, column.height = column[1], -y
		panel.columns[i] = column
	end
end

function refresh()
	if #panel.entries == 0 then createBoard() end
	for _, b in ipairs(panel.entries) do paintEntry(b) end
	layoutFavorites()
	layoutBoard()
	paintCounts()
	panel.mapButton:SetChecked(SC.db.warp.mapButton)
	if not panel.messageUntil then paintStatus() end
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
	panel.mapLabel = label
	panel.mapButton = S.Check(panel, nil, function(box)
		SC.db.warp.mapButton = not SC.db.warp.mapButton
		box:SetChecked(SC.db.warp.mapButton)
		WarpUI.UpdateMapButton()
	end)
	panel.mapButton.tooltipText = "Show a button on the world map that warps to the zone it shows, or out of the dungeon "
		.. "you're in. ScootsWarpMap has one too, so this one stays hidden while that addon is on."
	panel.status = S.Text(panel, "small")
	panel.status:SetPoint("LEFT", panel, "BOTTOMLEFT", PAD, PAD + CONTROL_H / 2)
end

-- Learning a warp fires no event, so while the screen is open it looks for one once a second. The list of warps can
-- also come in after the screen opens.
local function changed()
	local found = #panel.entries == 0 and TPortData ~= nil
	for _, b in ipairs(panel.entries) do
		found = found or b.state ~= Warp.State(b.warp.index)
	end
	return found
end

local function create(parent, width, height)
	panel = CreateFrame("Frame", nil, parent)
	panel.entries, panel.chips, panel.columns = {}, {}, {}

	panel.search = S.Input(panel, "SynastriaCompanionWarpSearch", SEARCH_W, "Search Warps", 40)
	panel.search:SetPoint("TOPLEFT", PAD, -PAD)
	panel.search:HookScript("OnTextChanged", function(self, user)
		if user then
			search = self:GetText()
			refresh()
		end
	end)
	panel.search:SetScript("OnEnterPressed", panel.search.ClearFocus)
	panel.counts = S.Text(panel, "small")

	local favorites = S.Text(panel, "small", C.heading)
	favorites:SetText("Favorites")
	panel.more = S.Text(panel, "small", C.muted)
	panel.scroll = CreateFrame("ScrollFrame", "SynastriaCompanionWarpBoard", panel, "UIPanelScrollFrameTemplate")
	panel.board = CreateFrame("Frame", nil, panel.scroll)
	panel.board:SetSize(width - 2 * PAD, 1)
	panel.scroll:SetScrollChild(panel.board)
	S.List.AutoHideBar(panel.scroll, "SynastriaCompanionWarpBoard")
	createFooter()
	panel.menu = S.Popover(panel, "More", MENU_W, { tooltip = "The world map's Warp button." })
	panel.menu:SetPoint("TOPRIGHT", -PAD, -PAD)

	-- the World Map Button box: in the footer, or behind More in a small window
	local function placeExtras(small)
		panel.menu:Give(panel)
		if small then
			panel.mapLabel:Hide()
			panel.menu:Take({ { panel.mapButton, label = "World Map Button", own = true } })
			panel.menu:Show()
		else
			panel.mapLabel:Show()
			panel.menu:Hide()
			panel.mapButton:ClearAllPoints()
			panel.mapButton:SetPoint("RIGHT", panel.mapLabel, "LEFT", -6, 0)
		end
	end
	function panel.fit(w, h)
		local class = SC.Window.WidthClass(w)
		local small = class == "small"
		if class ~= panel.class then
			panel.class = class
			placeExtras(small)
			-- the counts get a row of their own in a small window
			panel.counts:ClearAllPoints()
			if small then
				panel.counts:SetPoint("LEFT", panel, "TOPLEFT", PAD, -PAD - CONTROL_H - GAP - COUNTS_H / 2)
			else
				panel.counts:SetPoint("RIGHT", panel, "TOPRIGHT", -PAD, -PAD - CONTROL_H / 2)
			end
		end
		panel.boardW, panel.height = w - 2 * PAD, h
		panel.search:SetWidth(small and panel.boardW - MENU_W - GAP or SEARCH_W)
		panel.favoritesTop = -PAD - CONTROL_H - GAP - (small and COUNTS_H + GAP or 0)
		favorites:SetPoint("LEFT", panel, "TOPLEFT", PAD, panel.favoritesTop - CHIP_H / 2)
		layoutFavorites()
		layoutBoard()
	end
	panel.fit(width, height)

	local nextCheck = 0
	panel:SetScript("OnUpdate", function()
		local now = GetTime()
		if panel.messageUntil and now >= panel.messageUntil then
			panel.messageUntil = nil
			paintStatus()
		end
		if now >= nextCheck then
			nextCheck = now + CHECK_TIME
			if changed() then refresh() end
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
	-- the bottom middle: other addons put their own buttons and coordinates in the corners, and map addons take what's
	-- anchored to the map's top left for a marker and move it with the map
	b:SetPoint("BOTTOM", WorldMapButton, "BOTTOM", 0, 8)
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
