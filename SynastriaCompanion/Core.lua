local ADDON, NS = ...

local SC = { version = GetAddOnMetadata and GetAddOnMetadata(ADDON, "Version") or "dev" }
NS.SC = SC
_G.SynastriaCompanion = SC

local DEFAULTS = {
	-- where the window is: { anchor, x, y } (S.PlaceWindow), empty for the default spot
	window = {},
	-- keep the window from being dragged or resized
	windowLocked = false,
	-- per screen: false gives that screen back to the game's own window
	replace = {},
	attunable = {},
	-- Transmog looks saved for every character: { name, text (the game's export string), slots, enchants }
	savedLooks = {},
	-- Auto Loot templates for every character: { filters = { [name] = { name, options, rules } },
	-- rules = { [name] = { name, rule } } } (LootTemplates.lua)
	lootTemplates = { filters = {}, rules = {} },
	-- perk loadouts by character GUID and name, and every character's Misc perks by perk ID (PerkLoadouts.lua)
	perkLoadouts = {},
	sharedPerks = {},
	-- the style kit's skin: "material", "classic" or "cognac"
	skin = "material",
	-- scale windows so their units are whole screen pixels
	pixelScale = true,
	-- the player's size for Companion's windows, from 1 (S.SetWindowScale)
	windowScale = 1,
	-- the sizes the player dragged the window to: "shared" and by screen key for those with a size of their own
	windowSizes = {},
	-- send this character's attune counts and answer "who needs this item" for friends
	share = true,
	-- ask online friends who needs an item when its tooltip shows, and list their answers on it
	askItems = true,
	-- attune counts heard from others and this account's characters (Friends.lua)
	friends = {},
	-- when each friend never heard from was last tried, so each is tried at most once a day (Friends.lua)
	probedAt = {},
	-- players not asked who needs an item, by account ID or "character:<name>" (the Friends screen's Ask column)
	noAsk = {},
	-- favorite warps by index, for every character, and whether the world map has a Warp button (Warp.lua)
	warp = { favorites = {}, mapButton = true },
}

-- What other addons may use, as SynastriaCompanion.API. Look it up when needed, since Companion may not be
-- installed or may load later. Fields are only ever added, and version goes up when they are. It stays in this
-- file: the client reads the .toc only at startup, so a new file would be skipped by a /reload after an update.
local API = { version = 3 }
SC.API = API

-- True while Companion's window is open.
function API.IsShown()
	local f = SC.Window and SC.Window.Frame()
	return f ~= nil and f:IsShown() ~= nil
end

-- Opens Companion's window on a screen, by its /scomp name ("bank", "lootdb"), passing the rest on as the game's
-- open function gets them (the item ID for "lootdb"). Returns true if it opened. Since version 2.
function API.Open(screen, ...)
	local known = false
	for _, s in ipairs(SC.db and SC.Window.screens or {}) do
		if s.key == screen then known = true end
	end
	if known then SC.Window.Open(screen, ...) end
	return known
end

-- Closes Companion's window. Since version 2.
function API.Close()
	SC.Window.Close()
end

-- For Synastria Build Suite, which has the same three. Since version 3.
-- Joins its Shared Perks list with Companion's and returns the one table both then use, or nil if it's too early (or
-- the loadout files are missing, after an update and only a /reload).
function API.ShareMiscPerks(records)
	return SC.PerkLoadouts and SC.PerkLoadouts.JoinShared(records)
end

-- Tells Companion the shared list changed.
function API.MiscPerksChanged()
	if SC.Perks.onChange then SC.Perks.onChange() end
end

-- The affix list and the same by ID, if Companion has read them already.
function API.AffixList()
	if SC.Affixes then return SC.Affixes.List() end
end

function SC:Print(fmt, ...)
	local msg = select("#", ...) > 0 and fmt:format(...) or fmt
	DEFAULT_CHAT_FRAME:AddMessage("|cffffc400Synastria Companion|r: " .. msg)
end

local function fill(db, defaults)
	for k, v in pairs(defaults) do
		if db[k] == nil then
			db[k] = type(v) == "table" and {} or v
		end
		if type(v) == "table" and type(db[k]) == "table" then fill(db[k], v) end
	end
end

-- Synastria's own events (RegisterForCustomEvent), as event name -> handlers. The game can rebuild its registry,
-- so registrations are renewed by SC.Hooks.Check.
SC.customHandlers = {}

function SC:OnCustomEvent(name, fn)
	local list = self.customHandlers[name] or {}
	self.customHandlers[name] = list
	list[#list + 1] = fn
	self:RegisterCustomEvents()
end

local registeredWith, registered = nil, {}
function SC:RegisterCustomEvents()
	if RegisterForCustomEvent then
		if registeredWith ~= RegisterForCustomEvent then
			registeredWith, registered = RegisterForCustomEvent, {}
		end
		for name, list in pairs(self.customHandlers) do
			if not registered[name] then
				registered[name] = true
				RegisterForCustomEvent(name, function(...)
					for _, fn in ipairs(list) do fn(...) end
				end)
			end
		end
	end
end

local events = CreateFrame("Frame")
SC.events = events
local handlers = {}

function SC:On(event, fn)
	handlers[event] = handlers[event] or {}
	table.insert(handlers[event], fn)
	events:RegisterEvent(event)
end

events:SetScript("OnEvent", function(_, event, ...)
	for _, fn in ipairs(handlers[event] or {}) do fn(...) end
end)

SC:On("ADDON_LOADED", function(name)
	if name == ADDON then
		SynastriaCompanionDB = SynastriaCompanionDB or {}
		fill(SynastriaCompanionDB, DEFAULTS)
		SC.db = SynastriaCompanionDB
		for _, fn in ipairs(SC.onLoad or {}) do fn() end
	end
end)

-- Runs fn once saved data is loaded.
function SC:OnLoad(fn)
	self.onLoad = self.onLoad or {}
	table.insert(self.onLoad, fn)
end
