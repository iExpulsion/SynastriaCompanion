local _, NS = ...
local SC = NS.SC

-- The Companion window: a movable panel with a sidebar of screens on the left and the selected screen on the
-- right. Each screen builds its own content once and is told when it's shown. The skin's border (S.metrics.edge)
-- goes around the same content area, so screens are the same size in every skin.
local Window = { screens = {} }
SC.Window = Window

local S = SC.Style
local C = S.colors

-- the usual size, and the narrowest
local USUAL_W, W, H = 1080, 560, 600
-- windows narrower than these start with the sidebar's icons alone, and put the title bar's settings behind a button
local NAMES_W, SETTINGS_W = 1080, 760
local TITLE_H, SIDEBAR_W, NAV_H, SECTION_H = 36, 170, 30, 20
-- the sidebar with icons alone: an icon's room between the widest skin's insets
local COMPACT_W = 46
Window.CONTENT_W, Window.CONTENT_H = W - SIDEBAR_W, H - TITLE_H

-- The layout a screen uses at its panel's width: "large", "medium" or "small". These are the panel's widths in a
-- window 1080 wide with the sidebar's names, and 760 wide with its icons.
function Window.WidthClass(width)
	return width >= 910 and "large" or width >= 714 and "medium" or "small"
end

-- Shows a table's columns for a layout: `less` are the ones medium and small leave out, `least` the ones only small does.
function Window.FitColumns(tbl, class, less, least)
	for _, key in ipairs(less) do tbl:SetColumnShown(key, class == "large") end
	for _, key in ipairs(least) do tbl:SetColumnShown(key, class ~= "small") end
end

-- The switch above a screen of several panes that a small window shows one at a time. panes = { { key, label,
-- tooltip } }, onPick(key). Returns the row to place, with its .buttons by key; row.Paint(key) marks the pane that
-- shows, or hides the switch without one.
function Window.PaneSwitch(panel, buttonW, panes, onPick)
	local row = CreateFrame("Frame", nil, panel)
	row:SetHeight(S.CONTROL_H)
	row.buttons = {}
	local prev
	for _, pane in ipairs(panes) do
		local b = S.Button(panel, pane.label, "secondary", buttonW, function()
			S.Dismiss()
			onPick(pane.key)
		end, pane.tooltip)
		if prev then b:SetPoint("LEFT", prev, "RIGHT", -1, 0) else b:SetPoint("LEFT", row, "LEFT", 0, 0) end
		row.buttons[pane.key] = b
		prev = b
	end
	function row.Paint(current)
		for key, b in pairs(row.buttons) do
			b:SetKind(key == current and "selected" or "secondary")
			if current then b:Show() else b:Hide() end
		end
	end
	return row
end

local frame
local current

-- The sidebar's sections and the screens in each, in order.
Window.SECTIONS = {
	{ label = "Character", screens = { "perks", "affixes", "transmog" } },
	{ label = "Attuning", screens = { "attunable", "attuned" } },
	{ label = "Items", screens = { "bank", "lootfilter", "lootdb" } },
	{ label = "World", screens = { "warp", "friends", "leaderboards" } },
}

-- The screens in sidebar order, each with its section label; screens no section names come last. It's asked for
-- every frame (by the minimap button's cast check), so it's built once and kept until a screen is added.
local ordered
local function buildOrder()
	local out, placed = {}, {}
	for _, section in ipairs(Window.SECTIONS) do
		for _, key in ipairs(section.screens) do
			for _, screen in ipairs(Window.screens) do
				if screen.key == key then
					screen.section = section.label
					out[#out + 1] = screen
					placed[screen] = true
				end
			end
		end
	end
	for _, screen in ipairs(Window.screens) do
		if not placed[screen] then out[#out + 1] = screen end
	end
	return out
end

function Window.Ordered()
	ordered = ordered or buildOrder()
	return ordered
end

-- The screen the window opens on when no screen is named: the last one shown, or the first.
function Window.Default()
	local first = Window.Ordered()[1]
	local last = SC.db and SC.db.lastScreen
	for _, screen in ipairs(Window.screens) do
		if screen.key == last then return screen end
	end
	return first
end

-- screen: { key, label, create(parent, width, height) -> panel, show(panel, ...), iconSpell = the spell whose icon
-- marks it in the sidebar (Synastria's View spell for it), icon = a texture instead, spell = the game's View spell
-- for it, needsSpell() = true while its data only comes from casting that spell, gameArgs() = what the Game Window
-- button passes the game's open function, size = { width, height } of the window for this screen until the player drags
-- it to another (default 1080x600, shrunk to fit the screen),
-- hook = { open = global, close = global, frame = global frame name, extra = { [global] = handler },
-- waitAFrame = true to take over only a game window still open a frame later } }
-- The panel has to follow the window's size in panel.fit(width, height), called when it changes (every frame of a drag),
-- with a layout for each Window.WidthClass. It's never smaller than Window.CONTENT_W x CONTENT_H.
function Window.AddScreen(screen)
	Window.screens[#Window.screens + 1] = screen
	ordered = nil
	local hook = screen.hook
	if hook then
		local function show(...) Window.Open(screen.key, ...) end
		local replace = { [hook.open] = show }
		if hook.close then replace[hook.close] = function() Window.Close(screen.key) end end
		for name, fn in pairs(hook.extra or {}) do replace[name] = fn end
		SC.Hooks.Register({ key = screen.key, frame = hook.frame, open = hook.open, close = hook.close, show = show,
			replace = replace, waitAFrame = hook.waitAFrame })
	end
end

local QUESTION = "Interface\\Icons\\INV_Misc_QuestionMark"

-- The icon for a screen in the sidebar and the minimap menu.
function Window.ScreenIcon(screen)
	local spellIcon = screen.iconSpell and select(3, GetSpellInfo(screen.iconSpell))
	return spellIcon or screen.icon or QUESTION
end

local function find(key)
	for _, screen in ipairs(Window.screens) do
		if screen.key == key then return screen end
	end
end

-- The most the screen has room for, less a margin and the window's border.
local SCREEN_MARGIN = 40
local function roomFor(f)
	local edge = 2 * S.metrics.edge
	local ratio = UIParent:GetEffectiveScale() / f:GetEffectiveScale()
	return (UIParent:GetWidth() or math.huge) * ratio - edge - SCREEN_MARGIN,
		(UIParent:GetHeight() or math.huge) * ratio - edge - SCREEN_MARGIN
end

-- Screens share the size the player drags the window to, but one with a size of its own keeps its own.
local function sizeKey(screen)
	return screen.size and screen.key or "shared"
end

-- How big the window is on a screen: as the player dragged it, else the screen's own size or the usual one; never
-- bigger than the room, though never smaller than the least it can be.
local function sizeFor(screen, f)
	local w, h = USUAL_W, H
	local dragged = SC.db.windowSizes[sizeKey(screen)]
	if dragged then
		w, h = dragged.width, dragged.height
	elseif screen.size then
		w, h = screen.size[1], screen.size[2]
	end
	local roomW, roomH = roomFor(f)
	return math.floor(math.max(W, math.min(w, roomW))), math.floor(math.max(H, math.min(h, roomH)))
end

-- Puts the window where it's saved: SC.db.window = { anchor, x, y }, the point that stays put when its size changes.
-- Without one it's at the style kit's spot, top middle of the screen, shared with Build Suite and Rotation Assist.
local function place(f)
	S.PlaceWindow(f, SC.db.window)
	SC.SnapPosition(f)
end

-- Saves where the window is now, by its anchor.
local function savePosition(f, anchor)
	anchor = anchor or SC.db.window.anchor or "TOP"
	local x, y = S.WindowSpot(f, anchor)
	if x then SC.db.window = { anchor = anchor, x = x, y = y } end
	place(f)
end

-- Up to 1.17.0 a moved window was saved as its SetPoint, in its own units. Those windows grew from their top left.
local function convertOldPosition(f)
	local old = SC.db.window
	if old.point then
		f:SetPoint(old.point, UIParent, old.relPoint, old.x, old.y)
		SC.db.window = {}
		savePosition(f, "TOPLEFT")
	end
end

local function paintNav()
	for _, b in ipairs(frame.nav) do b:SetSelected(b.screen.key == current) end
end

-- What the title bar's Window panel shows and sets (the kit's S.Settings.WindowPanel).
local function windowOptions(f, edge)
	return {
		frame = f,
		spot = function() return SC.db.window end,
		setSpot = function(spot)
			SC.db.window = spot
			place(f)
		end,
		size = function() return f:GetWidth() - 2 * edge, f:GetHeight() - 2 * edge end,
		setSize = function(w, h)
			SC.db.windowSizes[sizeKey(find(current))] = { width = w, height = h }
			Window.Rescaled()
		end,
		sizeLabel = function()
			local screen = find(current)
			return screen and screen.size and ("Size (%s Only)"):format(screen.label) or "Size"
		end,
		limits = function() return W, H, roomFor(f) end,
		locked = function() return SC.db.windowLocked end,
		setLocked = function(on)
			SC.db.windowLocked = on
			if on then f.sizer:Hide() else f.sizer:Show() end
		end,
		reset = function()
			SC.db.window, SC.db.windowSizes = {}, {}
			SC.SetWindowScale(1)
		end,
	}
end

local function createTitleBar(f, edge)
	local bar = CreateFrame("Frame", nil, f)
	bar:SetPoint("TOPLEFT", edge, -edge)
	bar:SetPoint("TOPRIGHT", -edge, -edge)
	bar:SetHeight(TITLE_H)
	bar:EnableMouse(true)
	bar:RegisterForDrag("LeftButton")
	bar:SetScript("OnDragStart", function()
		if not SC.db.windowLocked then
			S.Dismiss()
			SC.SecureCast.SetSuspended(true)
			bar.dragging = true
			f:StartMoving()
		end
	end)
	bar:SetScript("OnDragStop", function()
		if bar.dragging then
			bar.dragging = false
			f:StopMovingOrSizing()
			savePosition(f)
			SC.SecureCast.SetSuspended(false)
		end
	end)
	S.Rule(bar, "BOTTOM")

	local title = S.Text(bar, "normal")
	title:SetPoint("LEFT", S.PAD, 0)
	title:SetText("Synastria " .. S.Hex(C.accent, "Companion"))
	local version = S.Text(bar, "small", C.muted)
	version:SetPoint("LEFT", title, "RIGHT", S.GAP, 0)
	version:SetText("v" .. SC.version)
	local settings = S.Settings.TitleBar(bar, version, windowOptions(f, edge))
	f.settings = settings
	f.themePicker, f.snapBox = settings.theme, settings.snap

	local inset = (TITLE_H - S.CONTROL_H) / 2
	local close = S.Button(bar, "Close", "ghost", 56, function() f:Hide() end)
	close:SetPoint("RIGHT", -inset, 0)
	f.gameWindow = S.Button(bar, "Game Window", "ghost", 96, function()
		local key = current
		local screen = find(key)
		local arg = screen and screen.gameArgs and screen.gameArgs()
		f:Hide()
		SC.Hooks.OpenOriginal(key, arg)
	end, "Open the game's own window for this screen.")
	f.gameWindow:SetPoint("RIGHT", close, "LEFT", -S.GAP, 0)
end

-- The sidebar shows icons alone or names as the player chose with its arrow, at any size. Until they choose, it goes
-- by the window's width.
local function narrowSidebar()
	return frame.liveW < NAMES_W
end

function Window.IsCompact()
	local choice = SC.db.sidebar
	return choice == "icons" or (choice ~= "names" and narrowSidebar())
end

local function sidebarWidth()
	return Window.IsCompact() and COMPACT_W or SIDEBAR_W
end

-- Lays the sidebar out with its names, or compact: icons alone, a rule in place of each section's heading.
local function layoutSidebar()
	local compact = Window.IsCompact()
	local width = sidebarWidth()
	frame.compact = compact
	local edge = S.metrics.edge
	frame.side:SetWidth(width)
	frame.main:SetPoint("TOPLEFT", edge + width, -edge - TITLE_H)
	for _, heading in ipairs(frame.headings) do
		if compact then
			heading.label:Hide()
			heading.rule:Hide()
			heading.divider:Show()
		else
			heading.label:Show()
			heading.rule:Show()
			heading.divider:Hide()
		end
	end
	for _, b in ipairs(frame.nav) do
		b:SetWidth(width - 2 * (1 + S.metrics.navInset))
		b.icon:ClearAllPoints()
		if compact then
			b.label:Hide()
			b.icon:SetPoint("CENTER")
		else
			b.label:Show()
			b.icon:SetPoint("LEFT", b.iconX, 0)
		end
	end
	frame.compactButton:SetText(compact and "»" or "«")
	frame.compactButton.tooltipText = compact and "Show the screens' names in the sidebar."
		or "Shrink the sidebar to its icons, for more room on the screens."
end

-- Keeps the sidebar and title bar to the window's width as it changes, during a drag too.
local function followWidth(width)
	if width > 0 then
		frame.liveW = width
		if Window.IsCompact() ~= frame.compact then layoutSidebar() end
		frame.settings.SetCompact(width < SETTINGS_W)
	end
end

local function createSidebar(f, edge)
	local side = CreateFrame("Frame", nil, f)
	side:SetPoint("TOPLEFT", edge, -edge - TITLE_H)
	side:SetPoint("BOTTOMLEFT", edge, edge)
	side:SetWidth(SIDEBAR_W)
	side:SetHeight(H - TITLE_H)
	S.Sidebar(side)
	f.side = side
	local inset = 1 + S.metrics.navInset

	f.nav, f.headings = {}, {}
	local y, section = S.GAP, nil
	for i, screen in ipairs(Window.Ordered()) do
		if screen.section ~= section then
			section = screen.section
			local top = -y - (i > 1 and S.GAP or 0) - 4
			local heading = {}
			heading.label, heading.rule = S.SectionHeading(side, section or "", inset + S.PAD - 1, top)
			heading.divider = CreateFrame("Frame", nil, side)
			heading.divider:SetPoint("TOPLEFT", inset + 4, top)
			heading.divider:SetPoint("TOPRIGHT", -inset - 4, top)
			heading.divider:SetHeight(SECTION_H / 2 - 4)
			if i > 1 then S.Rule(heading.divider, "BOTTOM") end
			f.headings[#f.headings + 1] = heading
			y = y + (i > 1 and S.GAP or 0) + SECTION_H
		end
		local b = CreateFrame("Button", nil, side)
		b:SetHeight(NAV_H)
		b:SetPoint("TOPLEFT", inset, -y)
		b:SetPoint("TOPRIGHT", -inset, -y)
		b:SetWidth(SIDEBAR_W - 2 * inset)
		y = y + NAV_H
		S.NavEntry(b, screen.label, Window.ScreenIcon(screen))
		b.screen = screen
		b.iconX = select(4, b.icon:GetPoint()) or S.PAD
		b:SetScript("OnEnter", function(self)
			if Window.IsCompact() then S.ShowTip(self, "ANCHOR_RIGHT", { title = screen.label }) end
		end)
		b:SetScript("OnLeave", function() GameTooltip:Hide() end)
		b:SetScript("OnClick", function() Window.Open(screen.key) end)
		-- a screen that needs its spell cast gets it cast by the same click
		SC.SecureCast.Overlay(b, { spell = function() return SC.SecureCast.ScreenSpell(screen) end,
			onClick = function() Window.Open(screen.key) end })
		f.nav[i] = b
	end
	f.compactButton = S.Button(side, "", "ghost", 28, function() Window.SetCompact(not Window.IsCompact()) end)
	S.SetFont(f.compactButton.label, "huge")
	-- a new font takes its own color, so the button is painted again
	f.compactButton:SetKind("ghost")
	f.compactButton:SetPoint("BOTTOMRIGHT", -(COMPACT_W - 28) / 2, S.GAP + S.metrics.navInset)
end

-- Lays a screen's panel out for its size, in whole units; the zeros it reports before its first layout are left out.
local function fitPanel(panel, width, height)
	width, height = math.floor(width + 0.5), math.floor(height + 0.5)
	if width > 0 and height > 0 and (width ~= panel.fitW or height ~= panel.fitH) then
		panel.fitW, panel.fitH = width, height
		if panel.fit then panel.fit(width, height) end
	end
end

-- Gives the window a screen's size. The panel is told too, as it can still be hidden, with its last size.
local function fitScreen(screen, panel)
	local w, h = sizeFor(screen, frame)
	Window.Resize(w, h)
	fitPanel(panel, w - sidebarWidth(), h - TITLE_H)
end

local function createSizer(f, edge)
	f.sizer = S.Sizer(f, {
		limits = function()
			local roomW, roomH = roomFor(f)
			return W + 2 * edge, H + 2 * edge, roomW + 2 * edge, roomH + 2 * edge
		end,
		onStart = function() SC.SecureCast.SetSuspended(true) end,
		onStop = function(width, height)
			local screen = find(current)
			SC.db.windowSizes[sizeKey(screen)] = { width = width - 2 * edge, height = height - 2 * edge }
			savePosition(f)
			fitScreen(screen, f.panels[current])
			SC.SecureCast.SetSuspended(false)
		end,
		onReset = function()
			local screen = find(current)
			SC.db.windowSizes[sizeKey(screen)] = nil
			fitScreen(screen, f.panels[current])
		end,
		tooltip = { title = "Resize", text = "Drag to resize the window. Right-click for its usual size." },
	})
	if SC.db.windowLocked then f.sizer:Hide() end
end

local function create()
	S.RefreshFonts()
	local f = CreateFrame("Frame", "SynastriaCompanionFrame", UIParent)
	frame = f
	local edge = S.metrics.edge
	f.windowW, f.windowH, f.liveW = USUAL_W, H, USUAL_W
	f:SetSize(USUAL_W + 2 * edge, H + 2 * edge)
	-- the game's panel layer, with the bags and the auction house: whichever was clicked or opened last is on top
	f:SetFrameStrata("MEDIUM")
	f:SetToplevel(true)
	f:EnableMouse(true)
	f:SetMovable(true)
	f:SetClampedToScreen(true)
	SC.PixelScale(f)
	convertOldPosition(f)
	place(f)
	S.Frame(f, "window")
	tinsert(UISpecialFrames, "SynastriaCompanionFrame")
	f:Hide()

	createTitleBar(f, edge)
	createSidebar(f, edge)
	f.main = CreateFrame("Frame", nil, f)
	f.main:SetPoint("BOTTOMRIGHT", -edge, edge)
	layoutSidebar()
	createSizer(f, edge)
	f.panels = {}
	f:HookScript("OnSizeChanged", function(_, width) followWidth(math.floor(width + 0.5) - 2 * edge) end)

	f:SetScript("OnShow", function() PlaySound("igCharacterInfoOpen") end)
	f:SetScript("OnHide", function()
		PlaySound("igCharacterInfoClose")
		S.Dismiss()
		-- closing mid-drag (Escape) can skip OnDragStop
		f:StopMovingOrSizing()
		SC.SecureCast.SetSuspended(false)
		SC.Perks.WindowClosed()
	end)
	return f
end

-- Sets the window's size (without its frame), keeping its anchor where it is.
function Window.Resize(w, h)
	if frame and (frame.windowW ~= w or frame.windowH ~= h) then
		local edge = S.metrics.edge
		frame.windowW, frame.windowH = w, h
		frame:SetSize(w + 2 * edge, h + 2 * edge)
		frame.side:SetHeight(h - TITLE_H)
		followWidth(w)
		place(frame)
	end
end

-- Shrinks the sidebar to its icons, or shows the names again. The window keeps its size, and the screen fills the room.
-- Choosing what the width gives anyway leaves it to the width again.
function Window.SetCompact(on)
	if frame and (on and true or false) == narrowSidebar() then
		SC.db.sidebar = nil
	else
		SC.db.sidebar = on and "icons" or "names"
	end
	if frame then
		S.Dismiss()
		GameTooltip:Hide()
		layoutSidebar()
		local panel = frame.panels[current]
		if panel then fitScreen(find(current), panel) end
	end
end

-- Shows the window on a screen (default: the last one), passing the rest on to that screen.
function Window.Open(key, ...)
	frame = frame or create()
	local screen = find(key or current) or Window.Default()
	S.Dismiss()
	frame.sizer:Stop()
	current = screen.key
	SC.db.lastScreen = current
	for k, panel in pairs(frame.panels) do
		if k ~= current then panel:Hide() end
	end
	local panel = frame.panels[current]
	if not panel then
		local w, h = sizeFor(screen, frame)
		-- first, since the sidebar goes by the window's width
		Window.Resize(w, h)
		w, h = w - sidebarWidth(), h - TITLE_H
		panel = screen.create(frame.main, w, h)
		panel.fitW, panel.fitH = w, h
		panel:SetAllPoints(frame.main)
		panel:HookScript("OnSizeChanged", fitPanel)
		frame.panels[current] = panel
	end
	fitScreen(screen, panel)
	if SC.Hooks.HasOriginal(current) then frame.gameWindow:Show() else frame.gameWindow:Hide() end
	paintNav()
	frame:Show()
	frame:Raise()
	panel:Show()
	if screen.show then screen.show(panel, ...) end
	frame.settings.panel:Refresh()
end

-- Hides the window if it's on that screen (or on any screen without a key).
function Window.Close(key)
	if frame and (key == nil or key == current) then frame:Hide() end
end

-- Forgets the saved position and puts the window back at its default spot.
function Window.ResetPosition()
	SC.db.window = {}
	if frame then
		place(frame)
		frame.settings.panel:Refresh()
	end
end

-- After the window's saved size, its scale or pixel snapping changes: its anchor stays where it's saved, and it
-- shrinks if it no longer has the room.
function Window.Rescaled()
	if frame then
		if frame.panels[current] then fitScreen(find(current), frame.panels[current]) end
		place(frame)
	end
end

function Window.Toggle(key)
	if frame and frame:IsShown() and (key == nil or key == current) then frame:Hide() else Window.Open(key) end
end

function Window.Current()
	return frame and frame:IsShown() and current
end

function Window.Frame()
	return frame
end
