local _, NS = ...
local SC = NS.SC

-- The Perk Loadouts sheet: this character's loadouts under the account's Shared Perks, what loading the selected one
-- would change (for Shared Perks, a checklist of the Misc perks), and a name box to save the active perks or rename a
-- loadout.
local Sheet = {}
SC.PerkLoadoutSheet = Sheet

local W, LIST_H, CHANGES_H, LABEL_W, BUTTON_W, SUMMARY_W, STATUS_W, CHECK_W = 480, 128, 188, 44, 80, 130, 190, 40
local sheet
-- selected: a loadout's name, or PL.SHARED
local state = {}
Sheet.state = state

local function trimmed()
	return (sheet.name:GetText():gsub("^%s+", ""):gsub("%s+$", ""))
end

local function note(text)
	sheet.note:SetText(text or "")
end

local function enable(b, on)
	if on then b:Enable() else b:Disable() end
end

local function confirm(which, name, onAccept)
	local popup = StaticPopup_Show(which, name)
	if popup then popup.data = onAccept end
end

local function isShared()
	return state.selected == SC.PerkLoadouts.SHARED
end

local function selectedLoadout()
	return isShared() and state.selected or state.selected and SC.PerkLoadouts.Get(state.selected)
end

-- What the plan would change, a row per perk that turns on or off, per option, per ability and per skipped perk.
local function changeRows(plan)
	local S, C, rows = SC.Style, SC.Style.colors, {}
	local function add(id, status, color)
		local perk = PerkMgrPerks[id]
		rows[#rows + 1] = { perk = perk and perk.name or "Perk " .. id, status = status, color = color }
	end
	for _, id in ipairs(plan.activate) do add(id, "Activate", C.good) end
	for _, id in ipairs(plan.deactivate) do add(id, "Deactivate", C.bad) end
	for _, change in ipairs(plan.options) do
		for _, o in ipairs(SC.Perks.Options(change.id)) do
			if o.index == change.index then add(change.id, o.name .. (change.on and ": On" or ": Off"), C.warn) end
		end
	end
	for _, s in ipairs(plan.spells) do add(s.id, "Ability: " .. (GetSpellInfo(s.spell) or s.spell), C.warn) end
	for _, a in ipairs(plan.aspects) do
		rows[#rows + 1] = { perk = GetSpellInfo(a.spell) or "Aspect " .. a.spell, status = a.on and "Pet Aspect: On" or "Pet Aspect: Off",
			color = C.warn }
	end
	for _, s in ipairs(plan.skipped) do add(s.id, "Skipped: " .. s.reason, C.muted) end
	return rows
end

-- The Shared Perks checklist: each row with what loading would do to the perk, worded as in Build Suite's.
local function checklistRows(plan)
	local S, C = SC.Style, SC.Style.colors
	local look, changes = {}, {}
	local function add(id, text)
		changes[id] = changes[id] or {}
		table.insert(changes[id], text)
	end
	for _, id in ipairs(plan.activate) do look[id] = S.Hex(C.warn, "To Activate") end
	for _, id in ipairs(plan.deactivate) do look[id] = S.Hex(C.bad, "To Deactivate") end
	for _, s in ipairs(plan.skipped) do look[s.id] = S.Hex(C.muted, "Skipped: " .. s.reason) end
	for _, change in ipairs(plan.options) do
		for _, o in ipairs(SC.Perks.Options(change.id)) do
			if o.index == change.index then add(change.id, o.name .. (change.on and ": On" or ": Off")) end
		end
	end
	for _, s in ipairs(plan.spells) do add(s.id, "Ability: " .. (GetSpellInfo(s.spell) or s.spell)) end

	local rows = SC.PerkLoadouts.SharedRows()
	for _, row in ipairs(rows) do
		local parts = {}
		if look[row.id] then
			parts[1] = look[row.id]
		elseif row.on then
			parts[1] = S.Hex(C.muted, "Active")
		elseif not row.chosen and not row.locked then
			parts[1] = S.Hex(C.muted, "Not Chosen")
		end
		row.changes = changes[row.id]
		if row.changes then parts[#parts + 1] = S.Hex(C.warn, "Options Differ") end
		row.status = table.concat(parts, S.Hex(C.muted, ", "))
	end
	return rows
end

local function checklistTooltip(tt, row)
	tt:AddLine(row.name, 1, 1, 1)
	local desc = SC.Perks.Description(row.id, SC.Perks.Rank(row.id) or 1)
	if desc then tt:AddLine(desc, 1, 1, 1, true) end
	if row.changes then
		tt:AddLine("Loading changes:", 1, 0.82, 0)
		for _, text in ipairs(row.changes) do tt:AddLine("  " .. text, 1, 1, 1, true) end
	end
	local hint
	if row.locked then
		hint = "This perk can't be activated or deactivated."
	elseif row.chosen then
		hint = "Checked perks are on for every character, unchecked ones off. Click to switch."
	else
		hint = "Not chosen yet, so loadouts leave it as it is. To have them turn it off, check it, then uncheck it."
	end
	tt:AddLine(hint, 0.6, 0.6, 0.66, true)
	tt:AddLine("To change its options, set them in the perk's details and click Update Shared.", 0.6, 0.6, 0.66, true)
end

local function toggleShared(row)
	if not row.locked then
		local on = SC.PerkLoadouts.ToggleShared(row.id)
		PlaySound(on and "igMainMenuOptionCheckBoxOn" or "igMainMenuOptionCheckBoxOff")
		note()
		Sheet.Render()
		SC.PerksUI.Changed()
	end
end

local function loadTip(loadout, plan)
	local PL = SC.PerkLoadouts
	local tip
	if not loadout then
		tip = "Select a loadout first."
	elseif PL.CanLoad(plan) then
		tip = PL.NeedsInnkeeper(plan) and not SC.Perks.Writable()
			and "Change the options and abilities now. Activating and deactivating perks needs an innkeeper's Manage Perks."
			or "Make the changes listed above."
	elseif PL.NeedsInnkeeper(plan) then
		tip = "Perks are activated and deactivated at an innkeeper: talk to one and pick Manage Perks."
	else
		tip = "There's nothing to change."
	end
	return tip
end

function Sheet.Render()
	local PL, S, C = SC.PerkLoadouts, SC.Style, SC.Style.colors
	local loadout = selectedLoadout()
	if not loadout then state.selected = nil end
	local items = { PL.SHARED }
	for _, l in ipairs(PL.List()) do items[#items + 1] = l end
	sheet.list:SetItems(items, "", true)

	local plan = loadout and PL.Plan(loadout)
	local keepScroll = state.shown == state.selected
	if isShared() then
		sheet.changes.frame:Hide()
		sheet.checklist.frame:Show()
		sheet.checklist:SetItems(checklistRows(plan), "No Misc Perks to Show", keepScroll)
	else
		sheet.checklist.frame:Hide()
		sheet.changes.frame:Show()
		sheet.changes:SetItems(plan and changeRows(plan) or {}, loadout and "Your Perks Match This Loadout"
			or "Select a Loadout to See What It Would Change", keepScroll)
	end
	state.shown = state.selected

	local name = trimmed()
	enable(sheet.save, name ~= "")
	enable(sheet.rename, loadout ~= nil and not isShared() and name ~= "" and name ~= state.selected)
	enable(sheet.load, plan ~= nil and PL.CanLoad(plan))
	sheet.load.tooltipText = loadTip(loadout, plan)
	enable(sheet.delete, loadout ~= nil)
	if isShared() then
		sheet.delete:Hide()
		sheet.useCurrent:Show()
	else
		sheet.delete:Show()
		sheet.useCurrent:Hide()
	end
	sheet.stack:Layout()
	if plan and PL.NeedsInnkeeper(plan) and not SC.Perks.Writable() then
		sheet.session:SetText(S.Hex(C.warn, "Visit an Innkeeper to Activate Perks"))
	elseif isShared() and PL.Matches(plan) then
		sheet.session:SetText(S.Hex(C.good, "Your Misc Perks Match Shared Perks"))
	else
		sheet.session:SetText("")
	end
end

-- Redraws an open sheet after the character's perks change.
function Sheet.Refresh()
	if sheet and sheet:IsShown() then Sheet.Render() end
end

local function select(selected)
	state.selected = selected
	sheet.name:SetText(type(selected) == "string" and selected or "")
	sheet.name:UpdatePlaceholder()
	note()
	Sheet.Render()
end

-- Closes once everything is in place; otherwise it stays open, listing what's left.
local function load()
	local PL, S, C = SC.PerkLoadouts, SC.Style, SC.Style.colors
	local loadout = selectedLoadout()
	local plan = loadout and PL.Plan(loadout)
	if plan and PL.CanLoad(plan) then
		PL.Load(plan)
		PlaySound("igMainMenuOptionCheckBoxOn")
		if PL.Matches(PL.Plan(loadout)) then sheet:Hide() else note(S.Hex(C.good, "Loaded What It Could")) end
		Sheet.Refresh()
	end
end

local function save()
	local PL, S, C = SC.PerkLoadouts, SC.Style, SC.Style.colors
	local name = trimmed()
	local function commit()
		PL.Save(name)
		state.selected = name
		note(S.Hex(C.good, "Saved " .. name))
		Sheet.Render()
		SC.PerksUI.Changed()
	end
	if PL.Get(name) then confirm("SYNASTRIA_COMPANION_PERK_LOADOUT_REPLACE", name, commit) else commit() end
end

local function rename()
	local S, C = SC.Style, SC.Style.colors
	local name = trimmed()
	if SC.PerkLoadouts.Rename(state.selected, name) then
		state.selected = name
		note(S.Hex(C.good, "Renamed to " .. name))
		SC.PerksUI.Changed()
	else
		note(S.Hex(C.bad, "A Loadout Has That Name"))
	end
	Sheet.Render()
end

local function delete()
	local name = state.selected
	confirm("SYNASTRIA_COMPANION_PERK_LOADOUT_DELETE", name, function()
		SC.PerkLoadouts.Delete(name)
		select(nil)
		note(SC.Style.Hex(SC.Style.colors.muted, "Deleted " .. name))
		SC.PerksUI.Changed()
	end)
end

local function useCurrent()
	confirm("SYNASTRIA_COMPANION_SHARED_PERKS_REPLACE", nil, function()
		SC.PerkLoadouts.UseCurrentShared()
		note(SC.Style.Hex(SC.Style.colors.good, "Updated Shared Perks"))
		Sheet.Render()
		SC.PerksUI.Changed()
	end)
end

local function create()
	local S, C = SC.Style, SC.Style.colors
	-- the theme's dialog padding; the dialog grows by the difference from the kit's, so its contents keep their size
	local PAD, GAP, CONTROL_H = S.metrics.inset, S.GAP, S.CONTROL_H
	local grow = 2 * (PAD - S.PAD)
	local innerW = W - 2 * S.PAD
	S.RefreshFonts()
	local f = CreateFrame("Frame", "SynastriaCompanionPerkLoadouts", UIParent)
	f:SetWidth(W + grow)
	f:SetPoint("CENTER")
	f:SetFrameStrata("DIALOG")
	f:EnableMouse(true)
	f:SetMovable(true)
	f:RegisterForDrag("LeftButton")
	f:SetScript("OnDragStart", f.StartMoving)
	f:SetScript("OnDragStop", f.StopMovingOrSizing)
	SC.PixelScale(f)
	S.Frame(f, "popup")
	tinsert(UISpecialFrames, "SynastriaCompanionPerkLoadouts")
	f:HookScript("OnHide", S.Dismiss)
	f:Hide()

	f.stack = S.Stack(f, { width = innerW, onLayout = function(bottom) f:SetHeight(bottom + PAD) end })
	local function row(gap)
		local r = CreateFrame("Frame", nil, f)
		r:SetHeight(CONTROL_H)
		r:Show()
		f.stack:Add(r, { gap = gap, fill = true })
		return r
	end
	f.title = f.stack:Add(S.Text(f, "large"))
	f.title:SetHeight(16)
	f.title:SetText("Perk Loadouts")
	f.sub = f.stack:Add(S.Wrapped(f, "small", C.muted), { gap = 4 })
	f.sub:SetText("Loadouts are this character's. Shared Perks holds the Misc perks for every character, and each loadout applies them too.")
	local close = S.Button(f, "Close", "ghost", 56, function() f:Hide() end)
	close:SetPoint("TOPRIGHT", -PAD, -(PAD - 4))

	f.list = SC.Table.New(f, "SynastriaCompanionPerkLoadoutList", innerW, LIST_H, {
		columns = { { key = "name", label = "Loadout", width = innerW - SUMMARY_W, sortable = false },
			{ key = "summary", label = "", width = SUMMARY_W, sortable = false } },
		rowH = 20,
		cell = function(l, key)
			local text, color = l.name, C.text
			if key == "summary" then
				text, color = l == SC.PerkLoadouts.SHARED and "Every Character" or S.Count(#l.perks, "Perk"), C.muted
			end
			return text, color
		end,
		isSelected = function(l)
			return l == state.selected or (l ~= SC.PerkLoadouts.SHARED and l.name == state.selected)
		end,
		onClick = function(l) select(l == SC.PerkLoadouts.SHARED and l or l.name) end,
	})
	f.list.frame:Show()
	f.stack:Add(f.list.frame, { gap = PAD, height = LIST_H })

	-- the changes and the Shared Perks checklist take turns in one spot
	local lower = CreateFrame("Frame", nil, f)
	lower:SetSize(innerW, CHANGES_H)
	lower:Show()
	f.stack:Add(lower, { gap = GAP, height = CHANGES_H })
	f.changes = SC.Table.New(lower, "SynastriaCompanionPerkLoadoutChanges", innerW, CHANGES_H, {
		columns = { { key = "perk", label = "Changes", width = innerW - STATUS_W, sortable = false },
			{ key = "status", label = "", width = STATUS_W, sortable = false } },
		rowH = 20,
		cell = function(item, key) return item[key], key == "status" and item.color or C.text end,
	})
	f.changes.frame:SetPoint("TOPLEFT")
	f.checklist = SC.Table.New(lower, "SynastriaCompanionSharedPerkList", innerW, CHANGES_H, {
		columns = { { key = "on", label = "On", width = CHECK_W, sortable = false, check = true },
			{ key = "name", label = "Misc Perk", width = innerW - CHECK_W - STATUS_W, sortable = false, stretch = true },
			{ key = "status", label = "On This Character", width = STATUS_W, sortable = false } },
		rowH = 20,
		cell = function(row, key) return key ~= "on" and row[key] or "", C.text end,
		checked = function(row)
			local on
			if not row.locked then on = row.on end
			return on
		end,
		onCheck = toggleShared, onClick = toggleShared, tooltip = checklistTooltip,
	})
	f.checklist.frame:SetPoint("TOPLEFT")
	f.session = f.stack:Add(S.Text(f, "small"))
	f.session:SetHeight(12)

	local nameRow = row(GAP)
	local nameLabel = S.Text(nameRow, "small", C.muted)
	nameLabel:SetPoint("LEFT")
	nameLabel:SetText("Name")
	local nameW = innerW - LABEL_W - 2 * (BUTTON_W + GAP)
	f.name = S.Input(nameRow, "SynastriaCompanionPerkLoadoutName", nameW, "Loadout Name", 40)
	f.name:SetPoint("LEFT", LABEL_W, 0)
	f.name:HookScript("OnTextChanged", function(_, userInput)
		if userInput then Sheet.Render() end
	end)
	f.save = S.Button(nameRow, "Save", "secondary", BUTTON_W, save,
		"Save your active perks, options, abilities and Hunter pet aspects under the name in the box. Replaces a loadout of that name.")
	f.save:SetPoint("LEFT", f.name, "RIGHT", GAP, 0)
	f.rename = S.Button(nameRow, "Rename", "secondary", BUTTON_W, rename, "Give the selected loadout the name in the box.")
	f.rename:SetPoint("LEFT", f.save, "RIGHT", GAP, 0)

	local footer = row(PAD)
	f.load = S.Button(footer, "Load", "primary", BUTTON_W, load)
	f.load:SetPoint("RIGHT")
	f.delete = S.Button(footer, "Delete", "danger", BUTTON_W, delete, "Delete the selected loadout.")
	f.delete:SetPoint("RIGHT", f.load, "LEFT", -GAP, 0)
	f.useCurrent = S.Button(footer, "Use Current", "secondary", BUTTON_W, useCurrent,
		"Make Shared Perks match the Misc perks and options you have now. Perks only other classes have stay as they are.")
	f.useCurrent:SetPoint("RIGHT", f.load, "LEFT", -GAP, 0)
	f.note = S.Text(footer, "small", C.muted)
	f.note:SetPoint("LEFT")
	f.note:SetPoint("RIGHT", f.delete, "LEFT", -PAD, 0)
	return f
end

-- Opens the sheet on a loadout's name or PL.SHARED. With `saving` nothing is selected and the name box starts with a
-- fresh name.
function Sheet.Open(selected, saving)
	SC.Style.Dismiss()
	sheet = sheet or create()
	sheet:Show()
	select(selected)
	if saving then
		sheet.name:SetText(SC.PerkLoadouts.UniqueName("My Loadout"))
		sheet.name:UpdatePlaceholder()
		Sheet.Render()
	end
	sheet:Raise()
end

function Sheet.Hide()
	if sheet then sheet:Hide() end
end

function Sheet.Frame()
	return sheet
end

local function popup(text, button)
	return {
		text = text,
		button1 = button,
		button2 = CANCEL,
		OnAccept = function(self) self.data() end,
		timeout = 0,
		whileDead = true,
		hideOnEscape = true,
	}
end

StaticPopupDialogs["SYNASTRIA_COMPANION_PERK_LOADOUT_REPLACE"] =
	popup("A loadout named \"%s\" already exists. Replace it?", ACCEPT)
StaticPopupDialogs["SYNASTRIA_COMPANION_PERK_LOADOUT_DELETE"] = popup("Delete loadout \"%s\"?", DELETE)
StaticPopupDialogs["SYNASTRIA_COMPANION_SHARED_PERKS_REPLACE"] =
	popup("Replace Shared Perks with the Misc perks you have now? Every character's loadouts will use them.", ACCEPT)
