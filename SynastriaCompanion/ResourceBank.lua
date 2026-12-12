local _, NS = ...
local SC = NS.SC

-- The account's Resource Bank: what's in it, what was looted into it lately, and the server's withdraw and
-- deposit commands.
local Bank = {}
SC.ResourceBank = Bank

local STORED, RECENT = 13, 14
local WITHDRAW, DEPOSIT, DEPOSIT_ALL = 7, 8, 9

-- The game files many crafting materials as Trade Goods > Other; these words in a name (whole words, plural too,
-- first match wins) give them a group of their own or the group they belong with.
local OTHER_GROUPS = {
	{ "pigment", "Inscription" }, { "ink", "Inscription" }, { "parchment", "Inscription" },
	{ "vial", "Alchemy" }, { "flask", "Alchemy" }, { "oil", "Alchemy" }, { "mojo", "Alchemy" },
	{ "thread", "Cloth" }, { "dye", "Cloth" }, { "soul essence", "Cloth" },
	{ "orb", "Orbs & Runes" }, { "rune", "Orbs & Runes" },
	{ "pearl", "Gem" },
	{ "snapper", "Cooking" }, { "fish", "Cooking" }, { "suckerfish", "Cooking" }, { "blackmouth", "Cooking" },
	{ "salmon", "Cooking" }, { "eel", "Cooking" }, { "squid", "Cooking" }, { "spice", "Cooking" },
	{ "seasoning", "Cooking" },
	{ "scale", "Leather" },
	{ "saronite", "Metal & Stone" },
	{ "mote", "Elemental" }, { "sunmote", "Elemental" },
	{ "fang", "Creature Parts" }, { "sac", "Creature Parts" }, { "heart", "Creature Parts" },
	{ "claw", "Creature Parts" }, { "tooth", "Creature Parts" }, { "talon", "Creature Parts" },
	{ "ichor", "Creature Parts" }, { "eye", "Creature Parts" }, { "feather", "Creature Parts" },
	{ "wing", "Creature Parts" }, { "horn", "Creature Parts" },
	{ "flux", "Metal & Stone" }, { "vitriol", "Metal & Stone" },
}

-- The game files inks as Trade Goods > Parts, with the engineering parts.
local PARTS_GROUPS = {
	{ "ink", "Inscription" },
}

local function nameGroup(rules, name, fallback)
	local lower = (name or ""):lower()
	for _, rule in ipairs(rules) do
		if lower:find("%f[%a]" .. rule[1] .. "s?%f[%A]") then return rule[2] end
	end
	return fallback
end

-- Items the game files under the wrong group. Greater Cosmic Essence is Trade Goods > Elemental in the item data,
-- unlike every other essence; Engineer's Ink is an engineering part, unlike the other inks.
local BY_ID = {
	[34055] = "Enchanting",
	[10647] = "Engineering",
}

-- Game groups shown under another name.
local RENAMED = {
	Meat = "Cooking", ["Metal & Stone"] = "Ores & Metals", Herb = "Herbs", Leather = "Leather & Scales",
	Gem = "Gems", Jewelcrafting = "Gems", Parts = "Engineering", Devices = "Engineering", Explosives = "Engineering",
	["Armor Enchantment"] = "Enchanting", ["Weapon Enchantment"] = "Enchanting",
	Consumable = "Consumables", Quest = "Quest Items",
}

-- The type list's sections in order, each listed alphabetically. A group not named here goes in the last
-- section, with Other at the end.
Bank.SECTIONS = {
	{ label = "Gathering", groups = { "Ores & Metals", "Herbs", "Leather & Scales", "Cloth", "Cooking" } },
	{ label = "Crafting", groups = { "Elemental", "Enchanting", "Gems", "Alchemy", "Inscription", "Engineering" } },
	{ label = "Reagents", groups = { "Orbs & Runes", "Creature Parts", "Materials" } },
	{ label = "Other", groups = { "Consumables", "Quest Items" }, rest = true },
}

-- The groups present, as sections in order: { { label, groups = { names } } }, leaving out empty sections.
function Bank.Sections(present)
	local placed, out = {}, {}
	for _, section in ipairs(Bank.SECTIONS) do
		for _, g in ipairs(section.groups) do placed[g] = true end
	end
	for _, section in ipairs(Bank.SECTIONS) do
		local groups = {}
		for _, g in ipairs(section.groups) do
			if present[g] then groups[#groups + 1] = g end
		end
		if section.rest then
			for g in pairs(present) do
				if not placed[g] and g ~= "Other" then groups[#groups + 1] = g end
			end
		end
		table.sort(groups)
		if section.rest and present.Other then groups[#groups + 1] = "Other" end
		if #groups > 0 then out[#out + 1] = { label = section.label, groups = groups } end
	end
	return out
end

-- The group an item is listed under: its subclass for trade goods (Metal & Stone, Herb, Cloth...), otherwise its
-- class (Gem, Consumable...). Other, Miscellaneous and Parts are regrouped by name; a few items are placed by ID.
local function group(name, class, subclass, id)
	local result = BY_ID[id]
	if not result then
		local classes = { GetAuctionItemClasses and GetAuctionItemClasses() }
		local trade, misc = classes[6] or "Trade Goods", classes[11] or "Miscellaneous"
		result = (class and class ~= "") and class or "Other"
		if subclass and subclass ~= "" and class == trade then result = subclass end
		if result == "Other" or result == misc then
			result = nameGroup(OTHER_GROUPS, name, result)
		elseif result == "Parts" then
			result = nameGroup(PARTS_GROUPS, name, result)
		end
	end
	return RENAMED[result] or result
end
Bank.Group = group

-- Every stored item: { id, name, link, quality, icon, count, recent, group, crafted }. Crafted is false for all
-- after an update that added Data\Crafted.lua until the game restarts.
function Bank.Items()
	local out, crafted = {}, NS.Crafted or {}
	for i = 1, GetCustomGameDataCount(STORED) or 0 do
		local id = GetCustomGameDataIndex(STORED, i) or 0
		if id > 0 and id < 60000 then
			local name, link, quality, _, _, class, subclass, _, _, icon = GetItemInfoCustom(id)
			out[#out + 1] = { id = id, name = (name and name ~= "") and name or "Unknown Item", link = link,
				quality = quality or 1, icon = icon, count = GetCustomGameData(STORED, id) or 0,
				recent = GetCustomGameData(RECENT, id) or 0, group = group(name, class, subclass, id), crafted = crafted[id] == true }
		end
	end
	return out
end

function Bank.Withdraw(id)
	NotifyServer(2, WITHDRAW, tostring(id))
end

-- Sends every stack of one item from the bags to the bank.
function Bank.Deposit(id)
	NotifyServer(2, DEPOSIT, tostring(id))
end

-- Sends everything in the bags that the bank takes.
function Bank.DepositAll()
	NotifyServer(2, DEPOSIT_ALL, "")
end

function Bank.Changed()
	if Bank.onChange then Bank.onChange() end
end

SC:OnCustomEvent("SYNASTRIA_RESOURCE_BAG_CHANGED", Bank.Changed)
SC:On("BAG_UPDATE", Bank.Changed)
