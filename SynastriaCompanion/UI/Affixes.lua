local _, NS = ...
local SC = NS.SC

-- Affix Manager: the active spec's affix priority on the left, most wanted first, dragged to reorder, with the
-- game's presets; every affix with its stats on the right (clicking one adds it to the end). Changes are a draft
-- until Apply sends them. Replaces the window the game opens with OpenAffixMgr.
local AffixesUI = {}
SC.AffixesUI = AffixesUI

local S = SC.Style
local C = S.colors
local Affixes = SC.Affixes
local PAD, GAP, CONTROL_H = S.PAD, S.GAP, S.CONTROL_H
local ORDER_W, PRESET_W, STATS_W, BUTTON_W = 300, 120, 120, 80

local panel
-- what a small window shows: the order or every affix
local pane = "order"
-- draft: the edited order, nil while it's the spec's own; message: the last apply's outcome, until the next edit
local state = { slot = 1, search = "", stats = {}, statCount = 0 }
local draft, message

local STAT_COLOR = { 0.1, 1, 0.1 }

-- Each stat, biggest first, in the game's bonus-stat green, with its share of the item's affix budget when the
-- client data has one.
local function statLines(tt, id)
	local info = Affixes.Info(id)
	local stats = info and info.stats or {}
	local any = false
	for _, name in ipairs(stats) do
		local share = info.shares and info.shares[name]
		any = any or share ~= nil
		tt:AddDoubleLine(name, share and (share .. "%") or "", STAT_COLOR[1], STAT_COLOR[2], STAT_COLOR[3], 0.8, 0.8, 0.8)
	end
	if #stats == 0 then tt:AddLine("No stats", 0.6, 0.6, 0.66) end
	if any then
		tt:AddLine("Each share is part of the item's affix budget: a bigger share is more of that stat.", 0.6, 0.6, 0.66, true)
	end
end

local function enable(button, on)
	if on then button:Enable() else button:Disable() end
end

local refresh

-- The draft to change, started from the spec's order.
local function editing()
	draft = draft or Affixes.Copy(Affixes.Current())
	message = nil
	return draft
end

-- Order -----------------------------------------------------------------------------------------------------

local function renderOrder(order, now)
	panel.orderTitle:SetText(("Priority Order  %s"):format(S.Hex(C.muted, ("%d / %d"):format(#order, Affixes.SLOTS))))
	local list = panel.order
	list:Begin()
	for i, id in ipairs(order) do
		local changed = draft ~= nil and now ~= nil and now[i] ~= id
		local function remove()
			Affixes.Remove(editing(), i)
			refresh()
		end
		list:Add({
			text = S.Hex(C.muted, i .. ".") .. "  " .. Affixes.Name(id),
			status = changed and S.Hex(C.warn, "Changed") or nil,
			selected = i == state.slot,
			move = i, dragLabel = Affixes.Name(id),
			onRemove = remove, removeTip = "Take it out of the order.",
			onClick = function(_, mouse)
				if mouse == "RightButton" then
					remove()
				else
					state.slot = i
					refresh()
				end
			end,
			tooltip = function(tt)
				tt:AddLine(("%d. %s"):format(i, Affixes.Name(id)), unpack(C.accent))
				statLines(tt, id)
				if changed then
					tt:AddLine(" ")
					tt:AddLine(("Your spec has %s here."):format(now[i] and Affixes.Name(now[i]) or "nothing"), 0.8, 0.8, 0.8, true)
				end
				tt:AddLine(" ")
				tt:AddLine("Drag to change the order. Click the X or right-click to remove it.", 0.6, 0.6, 0.66, true)
			end,
		})
	end
	if #order == 0 then
		list:Add({ text = S.Hex(C.muted, "No Affixes Yet"), sub = panel.class == "small" and "Pick some under Affixes, or load a preset."
			or "Pick some on the right, or load a preset." })
	end
	list:End()
end

-- Picker ----------------------------------------------------------------------------------------------------

local function renderPicker(order)
	local list = panel.picker
	local only = state.statCount == 1 and next(state.stats)
	local sorted = only and Affixes.ByShare(only) or Affixes.Options()
	list:Begin()
	for _, info in ipairs(sorted) do
		if Affixes.Matches(info, state.search, state.stats) then
			local at = Affixes.Position(order, info.id)
			local share = only and info.shares[only]
			local parts = {}
			if at then parts[#parts + 1] = S.Hex(C.accent, "#" .. at) end
			if share then parts[#parts + 1] = S.Hex(C.muted, share .. "%") end
			list:Add({
				text = info.name, indent = 2,
				status = #parts > 0 and table.concat(parts, "  ") or nil,
				selected = at ~= nil and at == state.slot,
				onClick = function()
					if at then
						state.slot = at
						refresh()
					elseif Affixes.Add(editing(), info.id) then
						state.slot = #draft
						PlaySound("igMainMenuOptionCheckBoxOn")
						refresh()
					else
						UIErrorsFrame:AddMessage(("The order holds %d affixes; remove one first."):format(Affixes.SLOTS), 1, 0.3, 0.3)
					end
				end,
				tooltip = function(tt)
					tt:AddLine(info.name, unpack(C.accent))
					statLines(tt, info.id)
					tt:AddLine(" ")
					tt:AddLine(at and ("Number %d in the order. Click to select it."):format(at)
						or "Click to add it to the end of the order.", 0.6, 0.6, 0.66, true)
				end,
			})
		end
	end
	if list.count == 0 then
		local filtered = state.search ~= "" or state.statCount > 0
		list:Add({ text = S.Hex(C.muted, filtered and "No Affixes Match"
			or "The affix list loads with the game's attunement data.") })
	end
	list:End()
end

local function statsLabel()
	local label = "All Stats"
	if state.statCount == 1 then
		label = next(state.stats)
	elseif state.statCount > 1 then
		label = state.statCount .. " Stats"
	end
	return label
end

local function toggleStat(name)
	if name == "" then
		state.stats, state.statCount = {}, 0
	elseif state.stats[name] then
		state.stats[name] = nil
		state.statCount = state.statCount - 1
	else
		state.stats[name] = true
		state.statCount = state.statCount + 1
	end
	refresh()
end

local function statsSpec()
	local items = { { value = "", text = "All Stats", tooltip = "Show affixes with any stats." } }
	for _, name in ipairs(Affixes.Stats()) do items[#items + 1] = { value = name, text = name } end
	return {
		items = items, multi = true, placeholder = "Search Stats", emptyText = "No Stats Match",
		isSelected = function(name)
			return (name == "" and state.statCount == 0) or state.stats[name] == true
		end,
		onPick = toggleStat,
	}
end

-- Footer ----------------------------------------------------------------------------------------------------

local function statusText(order, now)
	local text
	if message then
		text = message
	elseif not now then
		text = S.Hex(C.muted, "Your Affix Order Loads With the Game's Data")
	elseif draft then
		local n = Affixes.Diff(draft)
		text = ("%d %s Changed: Apply Near an Innkeeper"):format(n, n == 1 and "Slot" or "Slots")
	elseif #order == 0 then
		text = S.Hex(C.muted, "No Affix Order Yet: Pick Affixes or Load a Preset")
	else
		text = S.Hex(C.muted, "Your Spec's Affix Order")
	end
	return text
end

local function setShown(f, shown)
	if shown then f:Show() else f:Hide() end
end

-- A small window has the order or the affixes, the rest both.
local function showPanes()
	local small = panel.class == "small"
	panel.panes.Paint(small and pane or nil)
	setShown(panel.left, not small or pane == "order")
	setShown(panel.pick, not small or pane == "affixes")
end

function refresh()
	if panel and panel:IsVisible() then
		showPanes()
		local now = Affixes.Current()
		if draft and now and Affixes.Same(draft, now) then draft = nil end
		local order = draft or now or {}
		if state.slot > math.max(#order, 1) then state.slot = math.max(#order, 1) end
		renderOrder(order, now)
		renderPicker(order)
		panel.stats:SetText(statsLabel())
		panel.preset:SetText("Load Preset")
		panel.status:SetText(statusText(order, now))
		enable(panel.apply, draft ~= nil and now ~= nil)
		enable(panel.reset, draft ~= nil)
		enable(panel.export, #order > 0)
	end
end

local function apply()
	if Affixes.Apply(Affixes.Plan(draft)) then
		message = S.Hex(C.muted, "Applying Affix Order...")
		refresh()
	end
end

local function export()
	S.CloseMenus()
	local order = draft or Affixes.Current() or {}
	SC.TextDialog.ShowExport("Export Affix Order",
		"Copy this to share the order or to paste it into another spec. The game's Item Affix Manager and Build Suite read it too.",
		Affixes.Encode(order))
end

local function import()
	S.CloseMenus()
	SC.TextDialog.AskImport("Import Affix Order",
		"Paste an order exported from Companion or the game's Item Affix Manager: up to 16 affix numbers, separated by commas.",
		function(text)
			local order = Affixes.Decode(text)
			if order then
				draft, message, state.slot = order, nil, 1
			else
				message = S.Hex(C.bad, "That Isn't an Affix Order")
			end
			refresh()
		end)
end

-- Construction ----------------------------------------------------------------------------------------------

local function create(parent, width, height)
	panel = CreateFrame("Frame", nil, parent)
	local footerH = CONTROL_H + PAD
	local wellH = height - PAD - footerH - PAD
	-- both wells have one row of controls, so their lists start level; the lists sit inside the wells' frames,
	-- however thick the theme draws them
	local listTop = PAD + CONTROL_H + GAP
	local listH = wellH - listTop - PAD
	local wi = 1 + S.metrics.wellInset

	panel.panes = SC.Window.PaneSwitch(panel, 72, {
		{ key = "order", label = "Order", tooltip = "Your spec's affix order." },
		{ key = "affixes", label = "Affixes", tooltip = "Every affix, to add to the order." },
	}, function(key)
		pane = key
		refresh()
	end)
	panel.panes:SetPoint("TOPLEFT", PAD, -PAD)

	-- left: the title and preset menu, then the order
	local left = CreateFrame("Frame", nil, panel)
	panel.left = left
	S.Well(left)
	panel.preset = S.Dropdown(left, PRESET_W, function(i)
		draft, message, state.slot = Affixes.Copy(Affixes.PRESETS[i].ids), nil, 1
		refresh()
	end)
	panel.preset:SetPoint("TOPRIGHT", -PAD, -PAD)
	local presets = {}
	for i, preset in ipairs(Affixes.PRESETS) do
		presets[i] = { value = i, text = preset.name, tooltip = ("Replace the order with the game's %s order."):format(preset.name) }
	end
	panel.preset:SetOptions(presets)
	panel.orderTitle = S.Text(left, "normal")
	panel.orderTitle:SetPoint("LEFT", left, "TOPLEFT", PAD, -(PAD + CONTROL_H / 2))
	panel.order = S.List.New(left, "SynastriaCompanionAffixOrder", ORDER_W - 20 - 2 * wi, listH, nil, 20)
	panel.order.scroll:SetPoint("TOPLEFT", wi, -listTop)
	panel.order:SetReorder(function(from, to)
		state.slot = Affixes.Move(editing(), from, to)
		refresh()
	end)

	-- right: a stat filter and a search box over every affix
	local pickW = width - ORDER_W - 3 * PAD
	local pick = CreateFrame("Frame", nil, panel)
	panel.pick = pick
	S.Well(pick)
	panel.stats = S.PickerButton(pick, STATS_W, statsSpec)
	panel.stats:SetPoint("TOPLEFT", PAD, -PAD)
	panel.stats.tooltipText = "Show only affixes with the stats you pick. With one picked, those giving the most of it come first."
	panel.search = S.Input(pick, "SynastriaCompanionAffixSearch", pickW - 2 * PAD - STATS_W - GAP, "Search Names or Stats", 40)
	panel.search:SetPoint("LEFT", panel.stats, "RIGHT", GAP, 0)
	panel.search:HookScript("OnTextChanged", function(self)
		state.search = (self:GetText() or ""):lower()
		refresh()
	end)
	panel.picker = S.List.New(pick, "SynastriaCompanionAffixPicker", pickW - 20 - 2 * wi, listH, nil, 20)
	panel.picker.scroll:SetPoint("TOPLEFT", wi, -listTop)

	-- footer: the status, then Export, Import, Reset and Apply at the right, the first two behind More unless large
	panel.apply = S.Button(panel, "Apply", "primary", BUTTON_W, apply,
		"Make this your spec's affix order. Needs an innkeeper nearby.")
	panel.apply:SetPoint("BOTTOMRIGHT", -PAD, PAD)
	panel.reset = S.Button(panel, "Reset", "secondary", BUTTON_W, function()
		draft, message = nil, nil
		refresh()
	end, "Go back to your spec's affix order.")
	panel.reset:SetPoint("RIGHT", panel.apply, "LEFT", -GAP, 0)
	panel.import = S.Button(panel, "Import", "secondary", BUTTON_W, import, "Paste an exported affix order.")
	panel.export = S.Button(panel, "Export", "secondary", BUTTON_W, export, "Copy the order to share it or use it in another spec.")
	panel.more = S.Popover(panel, "More", 70, { up = true, menuWidth = 160, tooltip = "Import or export the order." })
	panel.more:SetPoint("RIGHT", panel.reset, "LEFT", -GAP, 0)
	panel.status = S.Text(panel, "small")
	panel.status:SetPoint("LEFT", panel, "BOTTOMLEFT", PAD, PAD + CONTROL_H / 2)
	panel.status:SetJustifyH("LEFT")

	local function placeExtras(class)
		panel.more:Give(panel)
		if class == "large" then
			panel.more:Hide()
			for button, beside in pairs({ [panel.import] = panel.reset, [panel.export] = panel.import }) do
				button:ClearAllPoints()
				button:SetPoint("RIGHT", beside, "LEFT", -GAP, 0)
				button:SetWidth(BUTTON_W)
			end
		else
			panel.more:Take({ { panel.import }, { panel.export } })
			panel.more:Show()
		end
		panel.status:SetPoint("RIGHT", class == "large" and panel.export or panel.more, "LEFT", -PAD, 0)
	end

	-- Large and medium: the order beside the affixes. Small: the switch, then one of the two.
	function panel.fit(w, h)
		local class, last, inner = SC.Window.WidthClass(w), panel.class, w - 2 * PAD
		local small = class == "small"
		panel.class = class
		if class ~= last then placeExtras(class) end
		local top = PAD + (small and CONTROL_H + GAP or 0)
		local orderW = small and inner or class == "medium" and math.min(ORDER_W, math.floor(inner * 0.42)) or ORDER_W
		pickW = small and inner or inner - orderW - PAD
		wellH = h - top - footerH - PAD
		listH = wellH - listTop - PAD
		left:SetSize(orderW, wellH)
		left:SetPoint("TOPLEFT", PAD, -top)
		pick:SetSize(pickW, wellH)
		pick:SetPoint("TOPLEFT", small and PAD or orderW + 2 * PAD, -top)
		panel.search:SetWidth(pickW - 2 * PAD - STATS_W - GAP)
		panel.order:SetSize(orderW - 20 - 2 * wi, listH)
		panel.picker:SetSize(pickW - 20 - 2 * wi, listH)
		if last and class ~= last then refresh() end
	end
	panel.fit(width, height)
	showPanes()

	Affixes.onChange = function(text, color)
		if text then message = S.Hex(C[color], text) end
		refresh()
	end
	return panel
end

-- Switching specs shows the new spec's order; a draft stays, to apply to it.
SC:On("ACTIVE_TALENT_GROUP_CHANGED", function() refresh() end)

SC.Window.AddScreen({
	key = "affixes",
	label = "Affix Manager",
	iconSpell = 80334,
	create = create,
	show = function() refresh() end,
	hook = { open = "OpenAffixMgr", close = "CloseAffixMgr", frame = "ItemAttuneAffixMgr" },
})
