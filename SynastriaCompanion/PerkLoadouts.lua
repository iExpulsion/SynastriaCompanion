local _, NS = ...
local SC = NS.SC

-- Perk loadouts: the character's active perks with their options and chosen abilities, saved by name in
-- SC.db.perkLoadouts[guid][name] = { name, perks = { { id, opt, spell } }, pets = a Hunter's pet aspects as the game's
-- mask, saved only while a perk set allows any }.
-- Misc perks stay out of them. They live in Shared Perks, SC.db.sharedPerks[id] = { on, opt, known, spell, at = when it
-- was last chosen }, which every character's loadouts apply too. Some Misc perks and options belong to one class, so a
-- perk without a record, and an option bit missing from `known`, hasn't been chosen on any character that has it, and
-- loading leaves it be.
-- Synastria Build Suite's builds use the same list. With both addons on, they share one table, so a change in either
-- is there for both; each still saves it, since the game can't read the data of an addon that's off. Build Suite's
-- Perks.lua has the same rules: change them together.
local PL = {}
SC.PerkLoadouts = PL

local Perks = SC.Perks
local MISC_CAT = 19

-- Stands in for a loadout where only the Misc perks are meant.
PL.SHARED = { name = "Shared Perks", perks = {} }

local function byId(a, b) return a.id < b.id end

local function has(mask, index)
	return bit.band(mask, bit.lshift(1, index - 1)) ~= 0
end

local function store()
	local guid = UnitGUID("player")
	SC.db.perkLoadouts[guid] = SC.db.perkLoadouts[guid] or {}
	return SC.db.perkLoadouts[guid]
end

function PL.IsMisc(id)
	local perk = PerkMgrPerks and PerkMgrPerks[id]
	return perk ~= nil and perk.cat == MISC_CAT
end

local function usable(id)
	local perk = PerkMgrPerks[id]
	return perk ~= nil and not Perks.IsHidden(perk)
end

-- The active perks this character can use, as a set of IDs.
local function activeSet()
	local set = {}
	for i = 1, GetCustomGameDataCount(3) or 0 do
		local id = GetCustomGameDataIndex(3, i)
		if id and usable(id) and Perks.Active(id) then set[id] = true end
	end
	return set
end

-- Loadouts -----------------------------------------------------------------------------------------------------

function PL.List()
	local list = {}
	for _, loadout in pairs(store()) do list[#list + 1] = loadout end
	table.sort(list, function(a, b) return a.name:lower() < b.name:lower() end)
	return list
end

function PL.Get(name)
	return store()[name]
end

-- Saves the active perks under `name`, replacing a loadout of that name. Shared Perks learns the Misc perks and
-- options it has no choice for yet.
function PL.Save(name)
	local perks, pets = {}, nil
	for id in pairs(activeSet()) do
		if not PL.IsMisc(id) then
			perks[#perks + 1] = { id = id, opt = GetCustomGameData(10, id) or 0, spell = Perks.Ability(id) or 0 }
			if Perks.HasPetAspects(id) and Perks.PetAspectLimit(id) > 0 then pets = GetHunterBM() end
		end
	end
	table.sort(perks, byId)
	store()[name] = { name = name, perks = perks, pets = pets }
	PL.LearnShared()
	return store()[name]
end

-- Returns false when the new name is empty or taken.
function PL.Rename(old, new)
	local all = store()
	local ok = new ~= "" and all[old] ~= nil and (new == old or all[new] == nil)
	if ok then
		local loadout = all[old]
		all[old] = nil
		loadout.name = new
		all[new] = loadout
	end
	return ok
end

function PL.Delete(name)
	store()[name] = nil
end

function PL.UniqueName(base)
	local all, name, n = store(), base, 1
	while all[name] do
		n = n + 1
		name = ("%s %d"):format(base, n)
	end
	return name
end

-- Shared Perks -------------------------------------------------------------------------------------------------

-- Merges `from` into `into`: the choice made last wins, and option bits only one side knows are kept.
local function merge(into, from)
	for id, theirs in pairs(from) do
		local ours = into[id]
		if not ours then
			into[id] = theirs
		elseif ours ~= theirs then
			local newer, older = ours, theirs
			if (theirs.at or 0) > (ours.at or 0) then newer, older = theirs, ours end
			local missing = bit.bxor(older.known, bit.band(older.known, newer.known))
			newer.opt = bit.bor(newer.opt, bit.band(older.opt, missing))
			newer.known = bit.bor(newer.known, missing)
			into[id] = newer
		end
	end
end

local joined = false

local function buildSuite()
	return _G.SynastriaBuildSuite and _G.SynastriaBuildSuite.API
end

-- The other addon's half of sharing the list: takes theirs in, and returns the table both use from then on. Nil
-- before there's anything to share with.
function PL.JoinShared(theirs)
	local records
	if SC.db and PerkMgrPerks then
		records = SC.db.sharedPerks
		if records ~= theirs then merge(records, theirs) end
		joined = true
	end
	return records
end

-- The shared list: Build Suite's too once both addons and the perk data are there.
function PL.Shared()
	local api = not joined and PerkMgrPerks and buildSuite()
	local records = api and api.ShareMiscPerks and api.ShareMiscPerks(SC.db.sharedPerks)
	if records then
		SC.db.sharedPerks = records
		joined = true
	end
	return SC.db.sharedPerks
end

-- Lets Build Suite redraw after a change here.
local function sharedChanged()
	local api = buildSuite()
	if api and api.MiscPerksChanged then api.MiscPerksChanged() end
end

-- Records the perk as it is now. Options this character can't see keep what another class chose; with `missing`,
-- so does everything else already chosen.
local function record(id, missing)
	local all = PL.Shared()
	local r = all[id]
	if not r then
		r = { opt = 0, known = 0 }
		all[id] = r
	end
	if r.on == nil or not missing then
		r.on, r.spell, r.at = Perks.Active(id), Perks.Ability(id) or 0, time()
	end
	for _, o in ipairs(Perks.Options(id)) do
		if not o.run and not (missing and has(r.known, o.index)) then
			local mask = bit.lshift(1, o.index - 1)
			if has(r.opt, o.index) then r.opt = r.opt - mask end
			if o.on then r.opt = r.opt + mask end
			r.known = bit.bor(r.known, mask)
		end
	end
end

-- The Misc perks this character has a say in: learned ones it can use, and locked ones only while they're on.
local function eachMisc(fn)
	for id, perk in pairs(PerkMgrPerks) do
		if PL.IsMisc(id) and usable(id) and (Perks.Active(id) or (Perks.Rank(id) and not Perks.Locked(perk))) then fn(id) end
	end
end

function PL.LearnShared()
	eachMisc(function(id) record(id, true) end)
	sharedChanged()
end

-- Makes Shared Perks match every Misc perk this character has. Other classes' perks stay.
function PL.UseCurrentShared()
	eachMisc(function(id) record(id) end)
	sharedChanged()
end

function PL.Share(id)
	record(id)
	sharedChanged()
end

-- The Misc perks this character can use, for the Shared Perks checklist: { id, name, on, locked, chosen }.
function PL.SharedRows()
	local rows, records = {}, PL.Shared()
	for _, perk in ipairs(Perks.InCategory(MISC_CAT)) do
		local r, locked = records[perk.id], Perks.Locked(perk)
		local on = r ~= nil and r.on == true
		if locked then on = Perks.Active(perk.id) end
		rows[#rows + 1] = { id = perk.id, name = perk.name, on = on, locked = locked, chosen = r ~= nil }
	end
	return rows
end

-- Keeps a Misc perk on (with the options and ability the character has) or off for every character, without
-- changing this one until Shared Perks is loaded. Returns whether it's on.
function PL.ToggleShared(id)
	local r = PL.Shared()[id]
	local on = not (r and r.on)
	if on then
		record(id)
		r = PL.Shared()[id]
	end
	r.on, r.at = on, time()
	sharedChanged()
	return on
end

-- Whether Shared Perks already holds the perk as it is now.
function PL.IsShared(id)
	local r = PL.Shared()[id]
	local same = r ~= nil and (r.on == Perks.Active(id) or Perks.Locked(PerkMgrPerks[id]))
		and (r.spell or 0) == (Perks.Ability(id) or 0)
	for _, o in ipairs(same and Perks.Options(id) or {}) do
		if not o.run and not (has(r.known, o.index) and has(r.opt, o.index) == o.on) then same = false end
	end
	return same
end

-- Loading ------------------------------------------------------------------------------------------------------

-- The option changes that turn what the perk has into `opt`, only for the bits in `known` when given. Turning on one
-- of a group turns off the others, so a group's old choice is only turned off itself when nothing in it is wanted.
local function planOptions(plan, id, opt, known)
	local options, picked = Perks.Options(id), {}
	for _, o in ipairs(options) do
		if o.group and not o.run and has(opt, o.index) then picked[o.group] = true end
	end
	for _, o in ipairs(options) do
		local want = has(opt, o.index)
		local change = not o.run and want ~= o.on and (known == nil or has(known, o.index))
		if change and (want or not (o.required or picked[o.group or 0])) then
			plan.options[#plan.options + 1] = { id = id, index = o.index, on = want }
		end
	end
end

local function countIn(set, cat)
	local n = 0
	for id in pairs(set) do
		if Perks.SameCategory(cat, PerkMgrPerks[id].cat) then n = n + 1 end
	end
	return n
end

-- The pet aspects that turn on or off to match the loadout's.
local function planAspects(plan, loadout)
	local usesPets = false
	for _, w in ipairs(loadout.pets and loadout.perks or {}) do
		usesPets = usesPets or (usable(w.id) and Perks.HasPetAspects(w.id))
	end
	for _, a in ipairs(usesPets and Perks.PetAspects() or {}) do
		local want = has(loadout.pets, a.index)
		if want ~= a.on then
			plan.aspects[#plan.aspects + 1] = { spell = a.spell, on = want }
			plan.pets = loadout.pets
		end
	end
end

-- What loading would change, without changing anything: { activate, deactivate = { IDs }, options = { { id, index,
-- on } }, spells = { { id, spell } }, aspects = { { spell, on } }, pets = the pet aspect mask to set, or nil, skipped =
-- { { id, reason } } }. PL.SHARED plans the Misc perks alone.
function PL.Plan(loadout)
	local plan = { activate = {}, deactivate = {}, options = {}, spells = {}, aspects = {}, skipped = {} }
	planAspects(plan, loadout)
	local want, order = {}, {}
	for _, w in ipairs(loadout.perks) do
		if usable(w.id) then
			want[w.id] = true
			order[#order + 1] = w
		else
			plan.skipped[#plan.skipped + 1] = { id = w.id, reason = "Not Available" }
		end
	end

	local active = activeSet()
	for id in pairs(active) do
		local off
		if PL.IsMisc(id) then
			local r = PL.Shared()[id]
			off = r ~= nil and not r.on
		else
			off = loadout ~= PL.SHARED and not want[id]
		end
		if off and not Perks.Locked(PerkMgrPerks[id]) then plan.deactivate[#plan.deactivate + 1] = id end
	end
	table.sort(plan.deactivate)
	for _, id in ipairs(plan.deactivate) do active[id] = nil end

	local function turnOn(w)
		local perk = PerkMgrPerks[w.id]
		local limit = Perks.Limit(perk.cat)
		if not active[w.id] then
			if Perks.Locked(perk) then
				plan.skipped[#plan.skipped + 1] = { id = w.id, reason = "Can't Be Activated" }
			elseif limit and countIn(active, perk.cat) >= limit then
				plan.skipped[#plan.skipped + 1] = { id = w.id, reason = "Category Full" }
			else
				plan.activate[#plan.activate + 1] = w.id
				active[w.id] = true
			end
		end
	end
	local function settings(w)
		planOptions(plan, w.id, w.opt or 0, w.known)
		if (w.spell or 0) ~= 0 and Perks.Ability(w.id) ~= w.spell then
			plan.spells[#plan.spells + 1] = { id = w.id, spell = w.spell }
		end
	end
	for _, w in ipairs(order) do
		turnOn(w)
		settings(w)
	end

	local shared = {}
	for id, r in pairs(PL.Shared()) do
		if usable(id) then shared[#shared + 1] = { id = id, on = r.on, opt = r.opt, known = r.known, spell = r.spell } end
	end
	table.sort(shared, byId)
	for _, w in ipairs(shared) do
		-- a locked perk is on or off by the server's own rules, so only its options are the player's
		if w.on and not Perks.Locked(PerkMgrPerks[w.id]) then turnOn(w) end
		settings(w)
	end
	return plan
end

function PL.NeedsInnkeeper(plan)
	return #plan.activate + #plan.deactivate > 0
end

-- Pet aspects need their perk set active, so they wait for the innkeeper along with the perks.
local function petsReady(plan)
	return plan.pets ~= nil and (Perks.Writable() or not PL.NeedsInnkeeper(plan))
end

-- Whether loading would send anything right now.
function PL.CanLoad(plan)
	return #plan.options + #plan.spells > 0 or petsReady(plan) or (PL.NeedsInnkeeper(plan) and Perks.Writable())
end

function PL.Matches(plan)
	return not PL.NeedsInnkeeper(plan) and #plan.options + #plan.spells + #plan.aspects + #plan.skipped == 0
end

-- The loadout the character's perks match now, or nil.
function PL.Current()
	for _, loadout in ipairs(PL.List()) do
		if PL.Matches(PL.Plan(loadout)) then return loadout end
	end
end

-- Options and abilities change anywhere; perks turn on and off only in an innkeeper's session.
function PL.Load(plan)
	if Perks.Writable() then
		for _, id in ipairs(plan.deactivate) do
			NotifyServer(2, 2, tostring(id))
			SetCustomGameData(3, id, 0)
		end
		for _, id in ipairs(plan.activate) do
			NotifyServer(2, 1, tostring(id))
			SetCustomGameData(3, id, 1)
		end
	end
	for _, o in ipairs(plan.options) do Perks.SetOption(o.id, o.index, o.on) end
	for _, s in ipairs(plan.spells) do ChangeDruidSpec(s.id, s.spell) end
	if petsReady(plan) then ChangeHunterBM(plan.pets) end
	if UpdatePerkMgr then UpdatePerkMgr() end
	if Perks.onChange then Perks.onChange() end
end
