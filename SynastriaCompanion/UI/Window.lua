local _, NS = ...
local SC = NS.SC

-- The Companion window: a movable panel with a sidebar of screens on the left and the selected screen on the
-- right. Each screen builds its own content once and is told when it's shown. The skin's border (S.metrics.edge)
-- goes around the same content area, so screens are the same size in every skin.
local Window = { screens = {} }
SC.Window = Window

local S = SC.Style
local C = S.colors

local W, H = 900, 600
local TITLE_H, SIDEBAR_W, NAV_H, SECTION_H = 36, 170, 30, 20
-- the sidebar with icons alone: an icon's room between the widest skin's insets
local COMPACT_W = 46
Window.CONTENT_W, Window.CONTENT_H = W - SIDEBAR_W, H - TITLE_H

local frame
local current

-- The sidebar's sections and the screens in each, in order.
Window.SECTIONS = {
	{ label = "Character", screens = { "perks", "transmog", "warp" } },
	{ label = "Attunes", screens = { "attuned", "attunable", "affixes" } },
	{ label = "Loot", screens = { "lootfilter", "bank", "lootdb" } },
	{ label = "Community", screens = { "friends", "leaderboards" } },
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
-- button passes the game's open function, size = { width, height } of the window for this screen (default 900x600,
-- shrunk to fit the screen), resizable = true for a screen the player can drag to any size, whose panel.flex is the
-- S.Flex that lays it out (they share one size, SC.db.contentSize),
-- hook = { open = global, close = global, frame = global frame name, extra = { [global] = handler },
-- waitAFrame = true to take over only a game window still open a frame later } }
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

-- How big the window is on a screen, with the full sidebar: the size the player dragged it to on a resizable one,
-- else the screen's own or the default; never bigger than the room, though never smaller than the default.
local function sizeFor(screen, f)
	local w, h = W, H
	local dragged = screen.resizable and SC.db.contentSize
	if dragged then
		w, h = dragged.width + SIDEBAR_W, dragged.height + TITLE_H
	elseif screen.size then
		w, h = screen.size[1], screen.size[2]
	end
	local roomW, roomH = roomFor(f)
	return math.floor(math.max(W, math.min(w, roomW))), math.floor(math.max(H, math.min(h, roomH)))
end

-- The default spot is the style kit's, top middle of the screen, shared with Build Suite and Rotation Assist.
local function placeDefault(f)
	S.PlaceWindow(f)
end

local function savePosition(f)
	SC.SnapPosition(f)
	local point, _, relPoint, x, y = f:GetPoint()
	SC.db.window = { point = point, relPoint = relPoint, x = x, y = y }
end

local function paintNav()
	for _, b in ipairs(frame.nav) do b:SetSelected(b.screen.key == current) end
end

local function createTitleBar(f, edge)
	local bar = CreateFrame("Frame", nil, f)
	bar:SetPoint("TOPLEFT", edge, -edge)
	bar:SetPoint("TOPRIGHT", -edge, -edge)
	bar:SetHeight(TITLE_H)
	bar:EnableMouse(true)
	bar:RegisterForDrag("LeftButton")
	bar:SetScript("OnDragStart", function()
		S.Dismiss()
		SC.SecureCast.SetSuspended(true)
		f:StartMoving()
	end)
	bar:SetScript("OnDragStop", function()
		f:StopMovingOrSizing()
		savePosition(f)
		SC.SecureCast.SetSuspended(false)
	end)
	S.Rule(bar, "BOTTOM")

	local title = S.Text(bar, "normal")
	title:SetPoint("LEFT", S.PAD, 0)
	title:SetText("Synastria " .. S.Hex(C.accent, "Companion"))
	local version = S.Text(bar, "small", C.muted)
	version:SetPoint("LEFT", title, "RIGHT", S.GAP, 0)
	version:SetText("v" .. SC.version)
	local settings = S.Settings.TitleBar(bar, version)
	f.themePicker, f.sizePicker, f.snapBox = settings.theme, settings.size, settings.snap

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

local function sidebarWidth()
	return SC.db.compactSidebar and COMPACT_W or SIDEBAR_W
end

-- Lays the sidebar out with its names, or compact: icons alone, a rule in place of each section's heading.
local function layoutSidebar()
	local compact = SC.db.compactSidebar
	local width = sidebarWidth()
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
		or "Shrink the sidebar to its icons, for a narrower window."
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
			if SC.db.compactSidebar then S.ShowTip(self, "ANCHOR_RIGHT", { title = screen.label }) end
		end)
		b:SetScript("OnLeave", function() GameTooltip:Hide() end)
		b:SetScript("OnClick", function() Window.Open(screen.key) end)
		-- a screen that needs its spell cast gets it cast by the same click
		SC.SecureCast.Overlay(b, { spell = function() return SC.SecureCast.ScreenSpell(screen) end,
			onClick = function() Window.Open(screen.key) end })
		f.nav[i] = b
	end
	f.compactButton = S.Button(side, "", "ghost", 28, function() Window.SetCompact(not SC.db.compactSidebar) end)
	S.SetFont(f.compactButton.label, "huge")
	-- a new font takes its own color, so the button is painted again
	f.compactButton:SetKind("ghost")
	f.compactButton:SetPoint("BOTTOMRIGHT", -(COMPACT_W - 28) / 2, S.GAP + S.metrics.navInset)
end

-- Gives the window a screen's size. The panel is told too, as it can still be hidden, with its last size.
local function fitScreen(screen, panel)
	if screen.resizable or not panel.contentW then
		local w, h = sizeFor(screen, frame)
		panel.contentW, panel.windowH = w - SIDEBAR_W, h
	end
	Window.Resize(panel.contentW + sidebarWidth(), panel.windowH)
	if panel.flex then panel.flex:SetSize(panel.contentW, panel.windowH - TITLE_H) end
end

local function createSizer(f, edge)
	f.sizer = S.Sizer(f, {
		limits = function()
			local roomW, roomH = roomFor(f)
			return W - SIDEBAR_W + sidebarWidth() + 2 * edge, H + 2 * edge, roomW + 2 * edge, roomH + 2 * edge
		end,
		onStart = function() SC.SecureCast.SetSuspended(true) end,
		onStop = function(width, height)
			SC.db.contentSize = { width = width - 2 * edge - sidebarWidth(), height = height - 2 * edge - TITLE_H }
			fitScreen(find(current), f.panels[current])
			savePosition(f)
			SC.SecureCast.SetSuspended(false)
		end,
		onReset = function()
			SC.db.contentSize = nil
			fitScreen(find(current), f.panels[current])
		end,
		tooltip = { title = "Resize", text = "Drag to resize the window. Right-click for its usual size." },
	})
end

local function create()
	S.RefreshFonts()
	local f = CreateFrame("Frame", "SynastriaCompanionFrame", UIParent)
	frame = f
	local edge = S.metrics.edge
	f.windowW, f.windowH = W - SIDEBAR_W + sidebarWidth(), H
	f:SetSize(f.windowW + 2 * edge, H + 2 * edge)
	-- the game's panel layer, with the bags and the auction house: whichever was clicked or opened last is on top
	f:SetFrameStrata("MEDIUM")
	f:SetToplevel(true)
	f:EnableMouse(true)
	f:SetMovable(true)
	f:SetClampedToScreen(true)
	SC.PixelScale(f)
	local pos = SC.db.window
	if pos and pos.point then f:SetPoint(pos.point, UIParent, pos.relPoint, pos.x, pos.y) else placeDefault(f) end
	SC.SnapPosition(f)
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

-- Sets the window's size (without its frame), keeping it on the screen.
function Window.Resize(w, h)
	if frame and (frame.windowW ~= w or frame.windowH ~= h) then
		local edge = S.metrics.edge
		frame.windowW, frame.windowH = w, h
		frame:SetSize(w + 2 * edge, h + 2 * edge)
		frame.side:SetHeight(h - TITLE_H)
		SC.SnapPosition(frame)
	end
end

-- Shrinks the sidebar to its icons, or shows the names again. The window's width changes with it, so the screens
-- keep theirs.
function Window.SetCompact(on)
	SC.db.compactSidebar = on and true or false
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
	-- a screen's panel is laid out once, for the window size it was made at, and the window takes that size again
	-- each time the screen opens; a resizable one follows the window instead
	local panel = frame.panels[current]
	if not panel then
		local w, h = sizeFor(screen, frame)
		panel = screen.create(frame.main, w - SIDEBAR_W, h - TITLE_H)
		panel:SetAllPoints(frame.main)
		frame.panels[current] = panel
	end
	fitScreen(screen, panel)
	if screen.resizable then frame.sizer:Show() else frame.sizer:Hide() end
	if SC.Hooks.HasOriginal(current) then frame.gameWindow:Show() else frame.gameWindow:Hide() end
	paintNav()
	frame:Show()
	frame:Raise()
	panel:Show()
	if screen.show then screen.show(panel, ...) end
end

-- Hides the window if it's on that screen (or on any screen without a key).
function Window.Close(key)
	if frame and (key == nil or key == current) then frame:Hide() end
end

-- Forgets the saved position and puts the window back at its default spot.
function Window.ResetPosition()
	SC.db.window = {}
	if frame then
		placeDefault(frame)
		SC.SnapPosition(frame)
	end
end

-- After the window scale or pixel snapping changes: a window at the default spot goes back to it at its new size,
-- and a moved one saves where it now is in its new units. A resizable screen shrinks if it no longer has the room.
function Window.Rescaled()
	if frame then
		local screen = find(current)
		if screen and screen.resizable and frame.panels[current] then fitScreen(screen, frame.panels[current]) end
		if SC.db.window.point then
			savePosition(frame)
		else
			placeDefault(frame)
			SC.SnapPosition(frame)
		end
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
