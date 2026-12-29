local _, NS = ...
local SC = NS.SC

-- The character's warps: which are learned, casting one, the player's favorites, and the warp for the zone on the world
-- map. The game lists every warp in TPortData as { index, cat = continent, name, icon = spell, map = map name }.
local Warp = {}
SC.Warp = Warp

-- What CustomHasTeleport returns. A mastered warp can land on the player's own mark.
Warp.UNLEARNED, Warp.LEARNED, Warp.MASTERED, Warp.ATTUNED = 0, 1, 2, 3
Warp.STATES = { [0] = "Unlearned", "Learned", "Mastered", "Attuned" }
Warp.CONTINENTS = { "Eastern Kingdoms", "Kalimdor", "Outland", "Northrend" }
local CAST_TIME = 10

function Warp.All()
	return TPortData or {}
end

function Warp.State(index)
	return CustomHasTeleport and CustomHasTeleport(index) or Warp.UNLEARNED
end

-- Casts a learned warp to its own landing spot and returns true, or returns false.
function Warp.Go(index)
	local can = CustomTeleportDo ~= nil and Warp.State(index) ~= Warp.UNLEARNED
	if can then CustomTeleportDo(index) end
	return can
end

-- Makes where the player stands the landing spot of the zone's warp; the server only takes it for a mastered one.
function Warp.Mark()
	if CustomMarkDo then CustomMarkDo() end
end

-- How many warps are in each state, and whether any is mastered or better, so there's something to mark.
function Warp.Counts()
	local counts = { [0] = 0, 0, 0, 0 }
	for _, warp in ipairs(Warp.All()) do
		local state = Warp.State(warp.index)
		counts[state] = counts[state] + 1
	end
	return counts, counts[Warp.MASTERED] + counts[Warp.ATTUNED] > 0
end

-- Seconds a warp takes to cast at the player's haste.
function Warp.CastTime()
	return CAST_TIME / (1 + (GetCombatRatingBonus(CR_HASTE_SPELL) or 0) / 100)
end

function Warp.IsFavorite(index)
	return SC.db.warp.favorites[index] == true
end

function Warp.ToggleFavorite(index)
	SC.db.warp.favorites[index] = not Warp.IsFavorite(index) or nil
end

function Warp.Matches(warp, search)
	return search == "" or warp.name:lower():find(search:lower(), 1, true) ~= nil
end

-- The board's five columns, each a list of { label = heading, warps... } in the game's order: the Eastern Kingdoms and
-- Kalimdor over two columns each, the second without a heading, then Outland above Northrend. None until the game has
-- its list.
function Warp.Columns()
	local groups = {}
	for i, label in ipairs(Warp.CONTINENTS) do groups[i] = { label = label } end
	for _, warp in ipairs(Warp.All()) do
		local group = groups[warp.cat]
		group[#group + 1] = warp
	end
	local columns = {}
	for i = 1, 2 do
		local first, second = { label = groups[i].label }, { label = "" }
		for n, warp in ipairs(groups[i]) do
			local half = n <= math.ceil(#groups[i] / 2) and first or second
			half[#half + 1] = warp
		end
		columns[#columns + 1] = { first }
		columns[#columns + 1] = { second }
	end
	columns[#columns + 1] = { groups[3], groups[4] }
	return #Warp.All() > 0 and columns or {}
end

-- A warp's map name in capitals, spelled out as the game's own window does it: "#" is the zone's name without spaces
-- and apostrophes, "$" the first word of it.
local function mapName(warp)
	local name = warp.map
	if name == "#" then
		name = warp.name:gsub("[' ]", "")
	elseif name == "$" then
		name = warp.name:match("^%S+"):gsub("'", "")
	end
	return name and name:upper()
end

-- The zone outside each dungeon and raid, as warp index -> instance map IDs.
local ENTRANCES = {
	[0] = { 580, 585 }, [2] = { 568 }, [3] = { 329 }, [4] = { 289 }, [5] = { 189 }, [7] = { 33 }, [15] = { 90 },
	[16] = { 70 }, [21] = { 34 }, [22] = { 36 }, [24] = { 532 }, [25] = { 109 }, [27] = { 309 }, [29] = { 509, 531 },
	[31] = { 209, 269, 534, 560, 595 }, [33] = { 429 }, [34] = { 349 }, [37] = { 43, 47, 129 }, [38] = { 249 },
	[41] = { 389 }, [42] = { 48 }, [53] = { 540, 542, 543, 544 }, [54] = { 545, 546, 547, 548 },
	[56] = { 555, 556, 557, 558 }, [57] = { 564 }, [58] = { 565 }, [59] = { 550, 552, 553, 554 }, [61] = { 574, 575 },
	[63] = { 600, 604 }, [64] = { 599, 602, 603 }, [66] = { 608 }, [67] = { 631, 632, 649, 650, 658, 668 },
	[68] = { 533, 601, 615, 619, 724 }, [69] = { 624 }, [71] = { 576, 578, 616 }, [72] = { 229, 230, 409, 469 },
}

-- Warps by map name and by the instances they're outside of, built again if the game replaces its list.
local builtFrom, byMap, byInstance
local function build()
	if builtFrom ~= TPortData then
		builtFrom, byMap, byInstance = TPortData, {}, {}
		for _, warp in ipairs(Warp.All()) do
			local name = mapName(warp)
			if name then byMap[name] = warp end
			for _, map in ipairs(ENTRANCES[warp.index] or {}) do byInstance[map] = warp end
		end
	end
end

-- The warp of the zone the world map shows, or of the zone outside the dungeon the player is in when the map shows no
-- zone with a warp. Zones go by map name: their numbers shift when a map patch adds zones.
function Warp.ForWorldMap()
	local found
	if TPortData then
		build()
		local name = GetMapInfo()
		local zone = Custom_GetCurrentZoneOur and Custom_GetCurrentZoneOur() or 0
		found = name and byMap[name:upper()]
		-- instances carry this bit, with their map ID in the low ten
		if not found and zone >= 0x8000 and zone ~= 0xFFFF then found = byInstance[bit.band(zone, 0x3FF)] end
	end
	return found
end
