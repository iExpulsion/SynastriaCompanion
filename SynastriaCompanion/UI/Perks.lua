local _, NS = ...
local SC = NS.SC

-- Perks: the character's perks by category with how many each category allows, and a detail pane for the selected
-- perk's effect, set, options, ability and what unlocks its next rank. Replaces the game's Perk Manager, read-only
-- from the View Perks spell and writable at an innkeeper.
local PerksUI = {}
SC.PerksUI = PerksUI

local S = SC.Style
local C = S.colors
local Perks = SC.Perks
local PAD, GAP, CONTROL_H = S.PAD, S.GAP, S.CONTROL_H

local LIST_W, SEGMENT_W = 380, 64
local ICON_ROW, ICON, ICON_GAP = 36, 28, 4
local SET_INDENT = 12
local TOGGLE_Y = PAD + ICON_ROW + PAD
local SECTIONS_Y = TOGGLE_Y + CONTROL_H + PAD
local OPTION_H = 22
local QUESTION = "Interface\\Icons\\INV_Misc_QuestionMark"
local REFRESH_DELAY = 0.2
-- the server sends the new spec's perks a moment after the switch
local SPEC_DELAY = 2

local panel, state
local selected
-- which half a small window shows
local pane = "list"

local function spellIcon(id)
	return id and select(3, GetSpellInfo(id)) or QUESTION
end

local function categoryOf(perk, categories)
	for _, c in ipairs(categories) do
		if Perks.SameCategory(perk.cat, c.cat) then return c end
	end
end

-- List -------------------------------------------------------------------------------------------------------

-- Searching shows every group open, so a match is never hidden in a collapsed one.
local function collapsed(key, searching)
	return not searching and state.collapsed[key] == true
end

local function headerItem(key, label, counts, color)
	return { header = label, counts = counts, key = key, color = color }
end

-- Each category's heading color: a theme hue for the four general ones, the class color for a class category, and
-- the usual heading color for Misc. Class colors are made once each.
local CATEGORY_HUES = { [15] = "red", [16] = "blue", [17] = "green", [18] = "yellow" }
local CLASS_TOKENS = { "WARRIOR", "PALADIN", "HUNTER", "ROGUE", "PRIEST", "DEATHKNIGHT", "SHAMAN", "MAGE", "WARLOCK",
	nil, "DRUID" }
local classColors = {}

local function categoryColor(cat)
	local hue = CATEGORY_HUES[cat]
	local token = CLASS_TOKENS[cat]
	local raid = token and RAID_CLASS_COLORS and RAID_CLASS_COLORS[token]
	if raid and not classColors[cat] then classColors[cat] = { raid.r, raid.g, raid.b, 1 } end
	return hue and C[hue] or classColors[cat]
end

local function categoryCounts(c)
	local count, limit = Perks.ActiveCount(c.cat), Perks.Limit(c.cat)
	local counts = limit and ("%d / %d"):format(count, limit) or tostring(count)
	return S.Hex(limit and count >= limit and C.warn or C.muted, counts)
end

local function matches(perk, q)
	return q == "" or (perk.name or ""):lower():find(q, 1, true) ~= nil
end

-- A category's rows with each set's perks together under the set's own row, sets first in the order their first perk
-- comes, then the perks in no set.
local function groupBySet(rows)
	local groups, loose, index, out = {}, {}, {}, {}
	for _, row in ipairs(rows) do
		local set = Perks.SetOf(row.perk.id)
		if set then
			if not index[set] then
				index[set] = { set = set }
				groups[#groups + 1] = index[set]
			end
			row.indent = SET_INDENT
			table.insert(index[set], row)
		else
			loose[#loose + 1] = row
		end
	end
	for _, group in ipairs(groups) do
		out[#out + 1] = { set = group.set }
		for _, row in ipairs(group) do out[#out + 1] = row end
	end
	for _, row in ipairs(loose) do out[#out + 1] = row end
	return out
end

-- "2 / 3" for the set's counted perks, green once a bonus is active.
local function setCounts(set)
	local members, count = Perks.SetMembers(set)
	local active = false
	for _, b in ipairs(Perks.SetBonuses(set)) do active = active or b.active end
	return ("%d / %d"):format(count, #members), active and C.good or C.muted
end

local function categoryItems(q)
	local items, first = {}, nil
	local searching = q ~= ""
	for _, c in ipairs(Perks.Categories()) do
		local rows = {}
		for _, perk in ipairs(Perks.InCategory(c.cat)) do
			local shown = state.filter ~= "active" or Perks.Active(perk.id) or perk.id == selected
			if matches(perk, q) and shown then rows[#rows + 1] = { perk = perk } end
		end
		if #rows > 0 then
			local key = "cat" .. c.cat
			items[#items + 1] = headerItem(key, c.label, categoryCounts(c), categoryColor(c.cat))
			local grouped = groupBySet(rows)
			if not collapsed(key, searching) then
				for _, row in ipairs(grouped) do items[#items + 1] = row end
			end
			first = first or (grouped[1].perk or grouped[2].perk).id
		end
	end
	return items, first
end

local function taskItems(q)
	local items, first = {}, nil
	local searching = q ~= ""
	for _, g in ipairs(Perks.TaskList()) do
		local rows = {}
		for _, t in ipairs(g.perks) do
			local perk = PerkMgrPerks[t.id]
			if matches(perk, q) then rows[#rows + 1] = { perk = perk, task = t } end
		end
		if #rows > 0 or (not searching and g.party > 0) then
			local key = "task" .. g.header
			local counts = S.Hex(C.muted, tostring(#g.perks))
			if g.party > 0 then counts = counts .. S.Hex(C.accent, ("  +%d From Party"):format(g.party)) end
			items[#items + 1] = headerItem(key, g.name, counts)
			if not collapsed(key, searching) then
				for _, row in ipairs(rows) do items[#items + 1] = row end
			end
			first = first or rows[1] and rows[1].perk.id
		end
	end
	return items, first
end

local function listItems()
	local q = (state.search or ""):lower()
	if state.filter == "tasks" then return taskItems(q) end
	return categoryItems(q)
end

-- Progress counts can be fractional; whole numbers show without decimals.
local function amount(n)
	n = n or 0
	return n == math.floor(n) and tostring(n) or ("%.1f"):format(n)
end

-- "8/10" and its color: green "Max" at the last of several ranks, yellow at 0 for a perk that isn't learned.
local function rankText(perk, rank)
	local maxRank = Perks.MaxRank(perk)
	local text, color = (rank or 0) .. "/" .. maxRank, rank and C.muted or C.warn
	if rank and maxRank > 1 and rank >= maxRank then text, color = "Max", C.good end
	return text, color
end

local function cell(item, key)
	local perk, task = item.perk, item.task
	local rank = perk and Perks.Rank(perk.id)
	local text, color
	if item.set then
		if key == "name" then text, color = item.set.name, C.set
		elseif key == "on" then text, color = setCounts(item.set) end
	elseif key == "name" then
		text, color = perk.name, rank and C.text or C.muted
		if task and task.short and task.short ~= "" then text = text .. "  " .. S.Hex(C.muted, task.short) end
	elseif key == "rank" and task then
		text, color = task.progress and amount(task.progress) .. " / " .. amount(task.max) or "", C.muted
	elseif key == "rank" then
		text, color = rankText(perk, rank)
	elseif key == "on" then
		text, color = Perks.Active(perk.id) and "Active" or "", C.good
	end
	return text, color
end

local function rowTooltip(tt, item)
	local perk, task = item.perk, item.task
	if perk and task then
		tt:AddLine(perk.name, 1, 1, 1)
		tt:AddLine(task.text, 1, 1, 1, true)
		if task.progress then tt:AddLine(("Progress: %s / %s"):format(amount(task.progress), amount(task.max)), 1, 0.82, 0) end
		tt:AddLine("Click for details.", 0.6, 0.6, 0.66, true)
	elseif perk then
		tt:AddLine(perk.name, 1, 1, 1)
		local desc = Perks.Description(perk.id, Perks.Rank(perk.id) or 1)
		if desc then tt:AddLine(desc, 1, 1, 1, true) end
		local _, why = Perks.CanToggle(perk)
		tt:AddLine(why and "Click for details." or "Click for details. Right-click to " ..
			(Perks.Active(perk.id) and "deactivate" or "activate") .. " it.", 0.6, 0.6, 0.66, true)
	elseif item.set then
		tt:AddLine(item.set.name, 1, 1, 1)
		for _, b in ipairs(Perks.SetBonuses(item.set)) do tt:AddLine(b.text, 1, 1, 1, true) end
	elseif item.key then
		tt:AddLine(collapsed(item.key, (state.search or "") ~= "") and "Click to expand." or "Click to collapse.", 0.8, 0.8, 0.8)
		if item.key:find("^task") then
			tt:AddLine("Perks working toward the same kind of task. Party members on it help it progress.", 0.6, 0.6, 0.66, true)
		end
	end
end

-- Detail pane ------------------------------------------------------------------------------------------------

local function pooled(pool, i, make)
	pool[i] = pool[i] or make()
	return pool[i]
end

local function newOption(parent, width)
	local row = CreateFrame("Button", nil, parent)
	row:SetSize(width, OPTION_H)
	S.Highlight(row)
	row.check = S.Check(row, nil, function() row:Click() end)
	row.check:SetPoint("LEFT", 4, 0)
	row.label = S.Text(row, "small")
	row.label:SetPoint("LEFT", row.check, "RIGHT", 8, 0)
	row.label:SetPoint("RIGHT", -4, 0)
	row:SetScript("OnClick", function(self)
		local o = self.option
		if not (o.on and o.required) and Perks.SetOption(self.perk, o.index, not o.on) then
			PlaySound(o.on and "igMainMenuOptionCheckBoxOff" or "igMainMenuOptionCheckBoxOn")
			PerksUI.Refresh(true)
		end
	end)
	row:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
		GameTooltip:AddLine(self.option.name, 1, 1, 1)
		if self.option.tip and self.option.tip ~= "" then GameTooltip:AddLine(self.option.tip, 1, 0.82, 0, true) end
		if self.option.group then
			GameTooltip:AddLine(self.option.required and "One option in this group is always on; pick another to switch."
				or "Only one option in this group can be on at a time.", 0.6, 0.6, 0.66, true)
		end
		GameTooltip:Show()
	end)
	row:SetScript("OnLeave", function() GameTooltip:Hide() end)
	return row
end

-- A spell's icon to click in the details.
local function newIcon(parent)
	local b = CreateFrame("Button", nil, parent)
	b:SetSize(ICON, ICON)
	S.Panel(b, { 0, 0, 0, 1 }, C.border)
	b.icon = b:CreateTexture(nil, "ARTWORK")
	b.icon:SetPoint("TOPLEFT", 1, -1)
	b.icon:SetPoint("BOTTOMRIGHT", -1, 1)
	b.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
	local hover = S.Solid(b, "HIGHLIGHT", { 1, 1, 1, 0.15 })
	hover:SetAllPoints(b.icon)
	b:SetScript("OnLeave", function() GameTooltip:Hide() end)
	return b
end

-- One of a Hunter's pet aspects: a click turns it on or off, once that kind of beast has been tamed.
local function newAspect(parent)
	local b = newIcon(parent)
	b:SetScript("OnClick", function(self)
		local a = self.aspect
		if a.tamed or a.on then
			Perks.TogglePetAspect(a.index)
			PlaySound(a.on and "igMainMenuOptionCheckBoxOff" or "igMainMenuOptionCheckBoxOn")
			PerksUI.Refresh(true)
		end
	end)
	b:SetScript("OnEnter", function(self)
		local a = self.aspect
		GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
		GameTooltip:SetHyperlink("spell:" .. a.spell)
		if a.exotic then GameTooltip:AddLine("This is an exotic beast and needs the Beast Mastery talent.", 1, 0.2, 1, true) end
		if not a.tamed then GameTooltip:AddLine("You haven't tamed this kind of beast yet.", 1, 0.2, 0.2, true) end
		if a.tamed or a.on then
			GameTooltip:AddLine(a.on and "Click to turn it off." or "Click to turn it on.", 0.6, 0.6, 0.66, true)
		end
		GameTooltip:Show()
	end)
	return b
end

local function newAbility(parent)
	local b = newIcon(parent)
	b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
	b:SetScript("OnClick", function(self, mouse)
		local clear = mouse == "RightButton"
		Perks.SetAbility(self.perk, not clear and self.spell or nil)
		PlaySound(clear and "igMainMenuOptionCheckBoxOff" or "igMainMenuOptionCheckBoxOn")
		PerksUI.Refresh(true)
	end)
	b:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
		GameTooltip:SetHyperlink("spell:" .. self.spell)
		if bit.band(self.flags or 0, 1) ~= 0 then GameTooltip:AddLine("(This ability deals damage)", 1, 0.2, 0.2) end
		if bit.band(self.flags or 0, 2) ~= 0 then GameTooltip:AddLine("(This ability heals)", 0.2, 1, 0.2) end
		GameTooltip:AddLine("Left-click to choose it, right-click to clear the choice.", 0.6, 0.6, 0.66, true)
		GameTooltip:Show()
	end)
	return b
end

local function newAction(parent)
	local b = S.Button(parent, "", "secondary", 120, function(self) self.option.run(self, self.option.index - 1) end)
	return b
end

local function renderDetail()
	local d = panel.detail
	local perk = selected and PerkMgrPerks and PerkMgrPerks[selected]
	if perk then d.child:Show() d.none:Hide() else d.child:Hide() d.none:Show() end
	if perk then
		local id, width = perk.id, d.innerW
		local rank, maxRank = Perks.Rank(id), Perks.MaxRank(perk)
		local category = categoryOf(perk, Perks.Categories())
		d.icon:SetTexture(spellIcon(perk.icon))
		d.name:SetText(perk.name)
		d.sub:SetText((category and category.label .. "   " or "") .. (rank and ("Rank %d/%d"):format(rank, maxRank)
			.. (rank >= maxRank and " (Max)" or "") or S.Hex(C.warn, "Not Learned Yet: Its Effect Is Off")))

		local on = Perks.Active(id)
		local ok, why = Perks.CanToggle(perk)
		d.toggle:SetLabel(on and "Deactivate" or "Activate")
		if ok then d.toggle:Enable() else d.toggle:Disable() end
		d.toggle.tooltipText = why
		d.state:SetText(on and S.Hex(C.good, "Active") or S.Hex(C.muted, "Inactive"))
		local PL = SC.PerkLoadouts
		if PL and PL.IsMisc(id) then
			local shared = PL.IsShared(id)
			d.share:SetLabel(shared and "In Shared Perks" or "Update Shared")
			if shared then d.share:Disable() else d.share:Enable() end
			d.share:Show()
		else
			d.share:Hide()
		end

		local y = SECTIONS_Y
		local function header(fs, text)
			fs:ClearAllPoints()
			fs:SetPoint("TOPLEFT", PAD, -y)
			fs:SetText(text)
			fs:Show()
			y = y + 18
		end
		local function body(fs, text)
			fs:ClearAllPoints()
			fs:SetPoint("TOPLEFT", PAD, -y)
			fs:SetWidth(width)
			fs:SetText(text)
			fs:Show()
			y = y + (fs:GetStringHeight() or 14) + PAD
		end
		local function section(head, fs, title, text)
			if text and text ~= "" then
				header(head, title)
				body(fs, text)
			else
				head:Hide()
				fs:Hide()
			end
		end
		-- icons in rows across the pane, starting at y
		local perRow = math.max(1, math.floor((width + ICON_GAP) / (ICON + ICON_GAP)))
		local function placeIcon(b, i)
			b:ClearAllPoints()
			b:SetPoint("TOPLEFT", PAD + ((i - 1) % perRow) * (ICON + ICON_GAP),
				-(y + math.floor((i - 1) / perRow) * (ICON + ICON_GAP)))
			b:Show()
		end
		local function endIcons(count)
			y = y + math.ceil(count / perRow) * (ICON + ICON_GAP) + PAD
		end

		section(d.currentHead, d.current, rank and ("Rank %d (Current)"):format(rank) or "", rank and Perks.Description(id, rank))
		local nextRank = (rank or 0) + 1
		section(d.nextHead, d.next, ("Rank %d (%s)"):format(nextRank, rank and "Next" or "Once Learned"),
			perk.levels[nextRank] and Perks.Description(id, nextRank))
		section(d.maxHead, d.max, ("Rank %d (Max)"):format(maxRank),
			maxRank > nextRank and Perks.Description(id, maxRank))
		section(d.synergyHead, d.synergy, "Works With", Perks.Synergy(id))

		-- the chosen ability's name over an icon for each choice, or the game's picker when there's no list to show
		local hasAbility = Perks.HasAbility(perk)
		local abilities = hasAbility and Perks.Abilities(id) or {}
		if hasAbility then
			header(d.abilityHead, "Ability")
			local spell = Perks.Ability(id)
			d.abilityName:ClearAllPoints()
			d.abilityName:SetPoint("TOPLEFT", PAD, -y)
			d.abilityName:SetText(spell and (GetSpellInfo(spell) or tostring(spell)) or S.Hex(C.muted, "None Chosen"))
			d.abilityName:Show()
			y = y + 18
			for i, a in ipairs(abilities) do
				local b = pooled(d.abilities, i, function() return newAbility(d.child) end)
				local chosen = spell == a.spell
				b.perk, b.spell, b.flags = id, a.spell, a.flags
				b.icon:SetTexture(spellIcon(a.spell))
				b.icon:SetDesaturated(spell ~= nil and not chosen)
				b:SetBackdropBorderColor(unpack(chosen and C.accent or C.border))
				placeIcon(b, i)
			end
			if #abilities > 0 then
				d.choose:Hide()
				endIcons(#abilities)
			else
				d.choose.perk = id
				d.choose:ClearAllPoints()
				d.choose:SetPoint("TOPLEFT", PAD, -y)
				d.choose:Show()
				y = y + CONTROL_H + PAD
			end
		else
			d.abilityHead:Hide()
			d.abilityName:Hide()
			d.choose:Hide()
		end
		for i = #abilities + 1, #d.abilities do d.abilities[i]:Hide() end

		-- a Hunter's pet aspects, as icons in place of the option that opens the game's window for them
		local options, aspects = {}, {}
		for _, o in ipairs(Perks.Options(id)) do
			if o.pets then aspects = Perks.PetAspects() else options[#options + 1] = o end
		end
		if #aspects > 0 then
			local names, limit = {}, Perks.PetAspectLimit(id)
			for _, a in ipairs(aspects) do
				if a.on then names[#names + 1] = ((GetSpellInfo(a.spell) or tostring(a.spell)):gsub("^Aspect: ", "")) end
			end
			section(d.petHead, d.pet, "Pet Aspects   " .. S.Hex(#names > limit and C.warn or C.muted, ("%d / %d"):format(#names, limit)),
				#names > 0 and table.concat(names, ", ") or S.Hex(C.muted, "None Chosen"))
			y = y - PAD + ICON_GAP
			for i, a in ipairs(aspects) do
				local b = pooled(d.aspects, i, function() return newAspect(d.child) end)
				b.aspect = a
				b.icon:SetTexture(spellIcon(a.spell))
				b.icon:SetDesaturated(not a.tamed)
				b:SetAlpha((a.on or a.tamed) and 1 or 0.5)
				b:SetBackdropBorderColor(unpack(a.on and C.accent or C.border))
				placeIcon(b, i)
			end
			endIcons(#aspects)
		else
			section(d.petHead, d.pet)
		end
		for i = #aspects + 1, #d.aspects do d.aspects[i]:Hide() end

		local set = Perks.SetOf(id)
		if set then
			local members, count = Perks.SetMembers(set)
			local names = {}
			for _, member in ipairs(members) do
				names[#names + 1] = S.Hex(Perks.InSet(member) and C.good or C.muted, "    " .. PerkMgrPerks[member].name)
			end
			local lines = { table.concat(names, "\n") }
			for _, b in ipairs(Perks.SetBonuses(set)) do lines[#lines + 1] = b.text end
			if not Perks.SetCounts(id) then lines[#lines + 1] = S.Hex(C.muted, "This perk doesn't count toward the set.") end
			section(d.setHead, d.set, ("Set: %s   %s"):format(set.name or "", S.Hex(C.muted, ("%d / %d"):format(count, #members))),
				table.concat(lines, "\n\n"))
		else
			section(d.setHead, d.set)
		end

		local toggles, actions = 0, 0
		if #options > 0 then header(d.optionHead, "Options") else d.optionHead:Hide() end
		for _, o in ipairs(options) do
			if o.run then
				actions = actions + 1
				local b = pooled(d.actions, actions, function() return newAction(d.child) end)
				b.option = o
				b:SetLabel(o.name)
				b.tooltipText = o.tip
				b:ClearAllPoints()
				b:SetPoint("TOPLEFT", PAD, -y)
				b:Show()
				y = y + CONTROL_H + GAP
			else
				toggles = toggles + 1
				local row = pooled(d.options, toggles, function() return newOption(d.child, width + 8) end)
				row:SetWidth(width + 8)
				row.perk, row.option = id, o
				row.label:SetText(o.name)
				row.check:SetChecked(o.on)
				row:ClearAllPoints()
				row:SetPoint("TOPLEFT", PAD - 4, -y)
				row:Show()
				y = y + OPTION_H
			end
		end
		for i = toggles + 1, #d.options do d.options[i]:Hide() end
		for i = actions + 1, #d.actions do d.actions[i]:Hide() end
		if #options > 0 then y = y + PAD end

		local task = Perks.Task(id)
		if task then
			local lines = { task.text }
			if task.progress then
				lines[#lines + 1] = ("Progress: %s / %s"):format(S.Hex(C.heading, tostring(task.progress)), tostring(task.max))
			end
			if #task.notes > 0 then lines[#lines + 1] = S.Hex(C.muted, table.concat(task.notes, "\n")) end
			section(d.taskHead, d.task, task.unlock and "How to Unlock" or "How to Upgrade", table.concat(lines, "\n\n"))
		else
			section(d.taskHead, d.task)
		end

		local info = Perks.Info(id, rank)
		section(d.infoHead, d.info, "Notes", #info > 0 and S.Hex(C.muted, table.concat(info, "\n\n")) or nil)

		d.child:SetHeight(y)
		d.scroll:UpdateScrollChildRect()
		if d.scroll:GetVerticalScrollRange() > 0 then d.bar:Show() else d.bar:Hide() end
	end
end

-- Refresh ----------------------------------------------------------------------------------------------------

local function footer()
	local on = 0
	for id in pairs(PerkMgrPerks or {}) do
		if Perks.Active(id) and not Perks.IsHidden(PerkMgrPerks[id]) then on = on + 1 end
	end
	panel.status:SetText(S.Count(on, "Active Perk"))
	panel.session:SetText(Perks.Writable() and S.Hex(C.good, "At an Innkeeper: Perks Can Be Activated")
		or S.Hex(C.muted, "Visit an Innkeeper to Activate Perks"))
end

-- The Loadouts menu: the loadout the character's perks match is its label. The loadout files are newer than this
-- one, so after an update and only a /reload they're missing and the menu stays hidden until a restart.
local function loadoutOptions()
	local PL = SC.PerkLoadouts
	local options, list = { { heading = "Review and Load" } }, PL.List()
	for _, l in ipairs(list) do
		options[#options + 1] = { value = { loadout = l.name }, text = l.name,
			tooltip = S.Count(#l.perks, "Perk") .. ". Shows what would change before anything does." }
	end
	options[#options + 1] = { value = "shared", text = PL.SHARED.name,
		tooltip = "The Misc perks every character's loadouts apply. Shows what would change before anything does." }
	options[#options + 1] = { heading = "Loadouts" }
	options[#options + 1] = { value = "save", text = "Save Current Perks...",
		tooltip = "Save your active perks, options and abilities as a loadout for this character." }
	if #list > 0 then
		options[#options + 1] = { value = "manage", text = "Manage...", tooltip = "Load, rename or delete your loadouts." }
	end
	return options
end

local function pickLoadout(value)
	local selectedLoadout = type(value) == "table" and value.loadout or value == "shared" and SC.PerkLoadouts.SHARED or nil
	SC.PerkLoadoutSheet.Open(selectedLoadout, value == "save")
end

local function refreshLoadouts()
	local ready = SC.PerkLoadouts ~= nil and SC.PerkLoadoutSheet ~= nil and Perks.HasData()
	if ready then
		local current = SC.PerkLoadouts.Current()
		panel.loadouts:SetText(current and "Loadout: " .. current.name or "Loadouts")
		panel.loadouts:SetOptions(loadoutOptions())
		panel.loadouts:Show()
		SC.PerkLoadoutSheet.Refresh()
	else
		panel.loadouts:Hide()
	end
end

-- A small window has the list with its search, or the details.
local function showPanes()
	local small = panel.class == "small"
	local list, detail = not small or pane == "list", not small or pane == "detail"
	panel.panes.Paint(small and pane or nil)
	for _, f in ipairs({ panel.showAll, panel.showActive, panel.showTasks, panel.search, panel.table.frame }) do
		if list then f:Show() else f:Hide() end
	end
	-- hidden text has no height yet at a new width
	if detail and not panel.detail:IsShown() then panel.detail.layouts = 2 end
	if detail then panel.detail:Show() else panel.detail:Hide() end
end

function PerksUI.Refresh(keepScroll)
	panel.pending = nil
	showPanes()
	refreshLoadouts()
	local tasks = state.filter == "tasks"
	panel.showAll:SetKind((state.filter ~= "active" and not tasks) and "selected" or "secondary")
	panel.showActive:SetKind(state.filter == "active" and "selected" or "secondary")
	panel.showTasks:SetKind(tasks and "selected" or "secondary")
	panel.table:SetColumnLabel("rank", tasks and "Progress" or "Rank")
	if Perks.HasData() then
		local items, first = listItems()
		if not (selected and PerkMgrPerks[selected] and not Perks.IsHidden(PerkMgrPerks[selected])) then selected = first end
		local empty = (state.search or "") ~= "" and "No Perks Match"
			or tasks and "No Tasks: Activate a Perk to Work Toward Its Next Rank" or "No Active Perks"
		panel.table:SetItems(items, empty, keepScroll)
		footer()
	else
		selected = nil
		panel.table:SetItems({}, "Perk Data Hasn't Arrived from the Server Yet")
		panel.status:SetText("")
		panel.session:SetText("")
	end
	renderDetail()
end

-- Asks for a refresh shortly, so a burst of updates from the server redraws once.
function PerksUI.Changed(delay)
	if panel and panel:IsVisible() then
		panel.pending = math.max(panel.pending or 0, GetTime() + (delay or REFRESH_DELAY))
		panel.keepScroll = true
	end
end

local function toggle(id)
	if Perks.Toggle(id) then
		PlaySound(Perks.Active(id) and "igMainMenuOptionCheckBoxOn" or "igMainMenuOptionCheckBoxOff")
		PerksUI.Refresh(true)
	end
end

-- Construction -----------------------------------------------------------------------------------------------

local function createDetail(width, height)
	local d = CreateFrame("Frame", nil, panel)
	S.Well(d)
	local wi = 1 + S.metrics.wellInset
	d.scroll = CreateFrame("ScrollFrame", "SynastriaCompanionPerkDetail", d, "UIPanelScrollFrameTemplate")
	d.scroll:SetPoint("TOPLEFT", wi, -wi)
	d.scroll:SetPoint("BOTTOMRIGHT", -12 - wi, wi)
	d.bar = S.ScrollBar(d.scroll, "SynastriaCompanionPerkDetail")
	local child = CreateFrame("Frame", nil, d.scroll)
	child:SetHeight(height)
	d.scroll:SetScrollChild(child)
	d.child = child
	function d.fit(w, h)
		d:SetSize(w, h)
		child:SetWidth(w - 12 - 2 * wi)
		d.innerW = w - 12 - 2 * wi - 2 * PAD
	end
	d.fit(width, height)

	d.none = S.Text(d, "small", C.muted)
	d.none:SetPoint("CENTER")
	d.none:SetText("Select a perk to see its details.")

	d.icon = child:CreateTexture(nil, "ARTWORK")
	d.icon:SetSize(ICON_ROW, ICON_ROW)
	d.icon:SetPoint("TOPLEFT", PAD, -PAD)
	d.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
	d.name = S.Text(child, "large")
	d.name:SetPoint("TOPLEFT", d.icon, "TOPRIGHT", GAP, -3)
	d.name:SetPoint("RIGHT", -PAD, 0)
	d.sub = S.Text(child, "small", C.muted)
	d.sub:SetPoint("TOPLEFT", d.name, "BOTTOMLEFT", 0, -4)
	d.sub:SetPoint("RIGHT", -PAD, 0)
	d.toggle = S.Button(child, "Activate", "primary", 100, function() toggle(selected) end)
	d.toggle:SetPoint("TOPLEFT", PAD, -TOGGLE_Y)
	d.state = S.Text(child, "small")
	d.state:SetPoint("LEFT", d.toggle, "RIGHT", GAP, 0)
	d.share = S.Button(child, "Update Shared", "secondary", 110, function()
		SC.PerkLoadouts.Share(selected)
		PerksUI.Refresh(true)
	end, "Shared Perks holds the Misc perks every character's loadouts apply. Save this perk there as it is now, on or off, with its options.")
	d.share:SetPoint("TOPRIGHT", -PAD, -TOGGLE_Y)

	for _, key in ipairs({ "current", "next", "max", "synergy", "pet", "set", "task", "info" }) do
		d[key .. "Head"] = S.Text(child, "normal", C.heading)
		d[key] = S.Text(child, "small")
		d[key]:SetJustifyH("LEFT")
	end
	d.abilityHead = S.Text(child, "normal", C.heading)
	d.abilityName = S.Text(child, "small")
	d.choose = S.Button(child, "Choose Ability", "secondary", 110, function(self)
		Perks.ChooseAbility(self.perk, function() PerksUI.Refresh(true) end)
	end, "Pick the ability this perk improves.")
	d.optionHead = S.Text(child, "normal", C.heading)
	d.options, d.actions, d.abilities, d.aspects = {}, {}, {}, {}
	return d
end

local function create(parent, width, height)
	SC.db.perks = SC.db.perks or {}
	state = SC.db.perks
	state.collapsed = state.collapsed or {}
	panel = CreateFrame("Frame", nil, parent)
	panel:SetSize(width, height)

	panel.showAll = S.Button(panel, "All", "selected", SEGMENT_W, function()
		state.filter = "all"
		PerksUI.Refresh()
	end, "Show every perk your character can have.")
	panel.showAll:SetPoint("TOPLEFT", PAD, -PAD)
	panel.showActive = S.Button(panel, "Active", "secondary", SEGMENT_W, function()
		state.filter = "active"
		PerksUI.Refresh()
	end, "Show only active perks.")
	panel.showActive:SetPoint("LEFT", panel.showAll, "RIGHT", -1, 0)
	panel.showTasks = S.Button(panel, "Tasks", "secondary", SEGMENT_W, function()
		state.filter = "tasks"
		PerksUI.Refresh()
	end, "Show what your active perks are working toward, and your progress on each.")
	panel.showTasks:SetPoint("LEFT", panel.showActive, "RIGHT", -1, 0)
	panel.search = S.Input(panel, "SynastriaCompanionPerkSearch", 100, "Search Perks", 40)
	panel.search:SetPoint("LEFT", panel.showTasks, "RIGHT", GAP, 0)
	panel.search:HookScript("OnTextChanged", function(self, user)
		if user then
			state.search = self:GetText()
			panel.pending = GetTime() + 0.15
			panel.keepScroll = false
		end
	end)
	panel.search:SetScript("OnEnterPressed", panel.search.ClearFocus)

	panel.loadouts = S.Dropdown(panel, 220, pickLoadout)
	panel.loadouts:SetPoint("TOPRIGHT", -PAD, -PAD)
	panel.loadouts.tooltipText = "Save your perks as a loadout, or load one."
	panel.panes = SC.Window.PaneSwitch(panel, 72, {
		{ key = "list", label = "Perks", tooltip = "Your character's perks." },
		{ key = "detail", label = "Details", tooltip = "The selected perk." },
	}, function(key)
		pane = key
		PerksUI.Refresh(true)
	end)
	panel.panes:SetPoint("TOPLEFT", PAD, -PAD)

	local barH = CONTROL_H + GAP
	local footerH = PAD + CONTROL_H + PAD

	panel.table = SC.Table.New(panel, "SynastriaCompanionPerkTable", LIST_W, height - PAD - barH - footerH, {
		columns = {
			{ key = "name", label = "Perk", width = 190, stretch = true, sortable = false },
			{ key = "rank", label = "Rank", width = 84, justify = "RIGHT", sortable = false },
			{ key = "on", label = "Active", width = 64, justify = "RIGHT", sortable = false },
		},
		rowH = 20, icons = true, cell = cell,
		icon = function(item) return item.perk and spellIcon(item.perk.icon) end,
		indent = function(item) return item.indent end,
		header = function(item) return item.header end, headerClicks = true, stickyHeaders = true,
		headerColor = function(item) return item.color end,
		headerStatus = function(item) return item.counts end,
		collapsed = function(item) return collapsed(item.key, (state.search or "") ~= "") end,
		isSelected = function(item) return item.perk ~= nil and item.perk.id == selected end,
		tooltip = rowTooltip,
		onClick = function(item, button)
			if item.key and (state.search or "") == "" then
				state.collapsed[item.key] = not state.collapsed[item.key] or nil
				PerksUI.Refresh(true)
			elseif item.perk then
				selected = item.perk.id
				if button == "RightButton" then
					toggle(selected)
				else
					pane = "detail"
					PerksUI.Refresh(true)
				end
			end
		end,
	})

	panel.detail = createDetail(LIST_W, LIST_W)
	-- Large and medium: the list, its search over it, beside the details, which take the width. Small: the switch and
	-- Loadouts, then the list under its search, or the details. The client measures wrapped text only once it has drawn
	-- it at its new width, so the details are laid out again on the next frame too.
	function panel.fit(w, h)
		local class, inner = SC.Window.WidthClass(w), w - 2 * PAD
		local small, changed = class == "small", class ~= panel.class
		panel.class = class
		local listW = small and inner or math.min(LIST_W, math.floor(inner / 2))
		local barY = PAD + (small and barH or 0)
		local detailX, detailY = small and PAD or PAD + listW + GAP, PAD + barH
		panel.loadouts:SetWidth(small and math.min(220, inner - 2 * 72 + 1 - GAP) or 220)
		panel.showAll:SetPoint("TOPLEFT", PAD, -barY)
		panel.search:SetWidth(listW - 3 * SEGMENT_W + 2 - GAP)
		panel.table.frame:SetPoint("TOPLEFT", PAD, -barY - barH)
		panel.table:SetSize(listW, h - barY - barH - footerH)
		panel.detail:SetPoint("TOPLEFT", detailX, -detailY)
		panel.detail.fit(w - PAD - detailX, h - detailY - footerH)
		panel.detail.layouts = 2
		if changed then showPanes() end
	end
	panel.fit(width, height)

	panel.status = S.Text(panel, "small")
	panel.status:SetPoint("LEFT", panel, "BOTTOMLEFT", PAD, PAD + CONTROL_H / 2)
	panel.session = S.Text(panel, "small")
	panel.session:SetPoint("RIGHT", panel, "BOTTOMRIGHT", -PAD, PAD + CONTROL_H / 2)

	panel:SetScript("OnUpdate", function()
		if panel.pending and GetTime() >= panel.pending then PerksUI.Refresh(panel.keepScroll) end
		if panel.detail.layouts then
			panel.detail.layouts = panel.detail.layouts > 1 and panel.detail.layouts - 1 or nil
			renderDetail()
		end
	end)
	panel:SetScript("OnHide", function()
		if SC.PerkLoadoutSheet then SC.PerkLoadoutSheet.Hide() end
	end)
	Perks.onChange = function() PerksUI.Changed() end
	return panel
end

local function show()
	panel.search:SetText(state.search or "")
	PerksUI.Refresh()
end

SC:On("ACTIVE_TALENT_GROUP_CHANGED", function() PerksUI.Changed(SPEC_DELAY) end)

-- Synastria Build Suite's innkeeper line opens its own window and then picks Manage Perks, so the server's open
-- call arrives with Build Suite already showing. Then the session starts without this window covering it, and
-- lasts until both windows are closed (Perks.WindowClosed).
local function openPerks(writeable)
	Perks.Begin(writeable)
	if not (writeable and Perks.BuildSuiteShown() and SC.Window.Current() ~= "perks") then
		SC.Window.Open("perks")
	end
end

SC.Window.AddScreen({
	key = "perks",
	label = "Perks",
	-- View Perks
	iconSpell = 80100,
	create = create,
	show = show,
	-- the game's window opens with the session this one has
	gameArgs = function() return Perks.Writable() end,
	hook = {
		open = "OpenPerkMgr",
		close = "ClosePerkMgr",
		extra = {
			OpenPerkMgr = openPerks,
			ClosePerkMgr = function()
				Perks.End()
				SC.Window.Close("perks")
			end,
			UpdatePerkMgr = function(...)
				local original = SC.Hooks.originals.UpdatePerkMgr
				if original then original(...) end
				PerksUI.Changed()
			end,
		},
	},
})
