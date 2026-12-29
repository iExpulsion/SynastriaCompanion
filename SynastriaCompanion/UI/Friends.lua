local _, NS = ...
local SC = NS.SC

-- Friends: the attune counts friends, guildmates, the group and this account's other characters have shared,
-- online players first. Companion's own screen; the game has no window for it.
local FriendsUI = {}
SC.FriendsUI = FriendsUI

local S = SC.Style
local C = S.colors
local Friends = SC.Friends
local PAD, GAP, CONTROL_H = S.PAD, S.GAP, S.CONTROL_H

local panel, tbl, state

-- count index in a record's counts for each count column
local COUNT_INDEX = { acc = 1, tf = 2, wf = 3, lf = 4, char = 5 }

local COLUMNS = {
	{ key = "name", label = "Player", width = 150, stretch = true },
	{ key = "relation", label = "Relation", width = 70 },
	{ key = "ask", label = "Ask", width = 44, sortable = false, check = true,
		tooltip = "Whether hovering an item asks them who needs it.",
		checkTooltip = "Ask them who needs the items you hover." },
	{ key = "acc", label = "Account", width = 74, defaultDesc = true,
		tooltip = "Items attuned on their whole account." },
	{ key = "char", label = "Character", width = 78, defaultDesc = true,
		tooltip = "Items attuned on the character that shared." },
	{ key = "tf", label = "Titanforged", width = 84, defaultDesc = true },
	{ key = "wf", label = "Warforged", width = 78, defaultDesc = true },
	{ key = "lf", label = "Lightforged", width = 82, defaultDesc = true },
	{ key = "seen", label = "Updated", width = 84, defaultDesc = true },
}

local RELATION_ORDER = Friends.RELATION_ORDER

local function count(n)
	return SC.Leaderboards.ValueText(n or 0, 1)
end

local function ago(t)
	local secs = time() - (t or 0)
	local text
	if secs < 60 then
		text = "Just Now"
	elseif secs < 3600 then
		text = ("%d Min Ago"):format(secs / 60)
	elseif secs < 86400 then
		text = ("%d Hr Ago"):format(secs / 3600)
	else
		local days = math.floor(secs / 86400)
		text = days == 1 and "1 Day Ago" or ("%d Days Ago"):format(days)
	end
	return text
end

local function classHex(class)
	local c = class and RAID_CLASS_COLORS and RAID_CLASS_COLORS[class]
	return c and ("|cff%02x%02x%02x"):format(c.r * 255, c.g * 255, c.b * 255) or "|cffc0c0c0"
end

local function sortValue(row, key)
	local v
	if COUNT_INDEX[key] then
		v = row.counts[COUNT_INDEX[key]] or 0
	elseif key == "seen" then
		v = row.seen or 0
	elseif key == "relation" then
		v = RELATION_ORDER[row.relation] or 9
	else
		v = row.name:lower()
	end
	return v
end

-- Online players before offline ones, then by the chosen column, then by name.
local function sortRows(rows)
	local key, desc = state.sort, state.desc
	table.sort(rows, function(a, b)
		local result
		if a.online ~= b.online then
			result = a.online
		else
			local va, vb = sortValue(a, key), sortValue(b, key)
			if va == vb then
				result = a.name < b.name
			elseif desc then
				result = va > vb
			else
				result = va < vb
			end
		end
		return result
	end)
end

local function render()
	local rows = Friends.Rows()
	sortRows(rows)
	local others, online = 0, 0
	for _, r in ipairs(rows) do
		if not r.own then
			others = others + 1
			if r.online then online = online + 1 end
		end
	end
	tbl:SetColumnShown("ask", SC.db.askItems)
	tbl:SetItems(rows, "Nobody Has Shared Yet", true)
	panel.status:SetText(S.Count(others, "Player") .. S.Hex(C.muted, "  |  ") .. online .. " Online")
	panel.share:SetChecked(SC.db.share)
	panel.ask:SetChecked(SC.db.askItems)
end

local function cell(row, key)
	local text, color
	if key == "name" then
		text = classHex(row.class) .. row.name .. "|r"
		if row.level and row.level > 0 then text = text .. S.Hex(C.muted, "  " .. row.level) end
		color = row.online and C.text or C.muted
	elseif key == "relation" then
		text, color = row.relation, C.muted
	elseif COUNT_INDEX[key] then
		text = count(row.counts[COUNT_INDEX[key]])
		color = row.online and C.text or C.muted
	elseif key == "seen" then
		text, color = ago(row.seen), C.muted
	end
	return text, color
end

local function tooltip(tt, row)
	tt:AddLine(classHex(row.class) .. row.name .. "|r")
	if row.relation ~= "" then
		tt:AddLine(row.relation .. (row.online and ", online" or ", offline"), unpack(C.muted))
	end
	local c = row.counts
	tt:AddLine(" ")
	tt:AddDoubleLine("Account", count(c[1]), 1, 1, 1, 1, 1, 1)
	tt:AddDoubleLine("   Titanforged / Warforged / Lightforged", count(c[2]) .. " / " .. count(c[3]) .. " / " .. count(c[4]),
		0.7, 0.7, 0.7, 1, 1, 1)
	tt:AddDoubleLine(row.name, count(c[5]), 1, 1, 1, 1, 1, 1)
	tt:AddDoubleLine("   Titanforged / Warforged / Lightforged", count(c[6]) .. " / " .. count(c[7]) .. " / " .. count(c[8]),
		0.7, 0.7, 0.7, 1, 1, 1)
	if #row.others > 0 then
		tt:AddLine(" ")
		tt:AddLine((row.own and "Your other characters: " or "Their other characters: ") .. table.concat(row.others, ", "),
			1, 1, 1, true)
	end
	tt:AddLine(" ")
	tt:AddLine("Updated " .. ago(row.seen):lower() .. ".", unpack(C.muted))
	if not row.own and SC.db.askItems and not Friends.Asked(row) then
		tt:AddLine("Not asked who needs the items you hover.", unpack(C.muted))
	end
	if not row.own then tt:AddLine("Right-click to forget them.", unpack(C.muted)) end
end

local function onClick(row, button)
	if button == "RightButton" and not row.own then Friends.Forget(row) end
end

-- Your own characters have no Ask box.
local function checked(row)
	local on
	if not row.own then on = Friends.Asked(row) end
	return on
end

local function onCheck(row)
	Friends.SetAsked(row, not Friends.Asked(row))
end

local function create(parent, width, height)
	SC.db.friendsScreen = SC.db.friendsScreen or { sort = "acc", desc = true }
	state = SC.db.friendsScreen
	panel = CreateFrame("Frame", nil, parent)

	panel.title = S.Text(panel, "large")
	panel.title:SetPoint("TOPLEFT", PAD, -PAD - 2)
	panel.title:SetText("Friends")
	panel.sub = S.Text(panel, "small", C.muted)
	panel.sub:SetPoint("TOPLEFT", panel.title, "BOTTOMLEFT", 0, -3)
	panel.sub:SetText("Attunes shared by friends who use Synastria Companion.")
	panel.refresh = S.Button(panel, "Refresh", "ghost", 70, function()
		Friends.Refresh()
		render()
	end, "Ask online friends for their attunes again, at most once a minute.")
	panel.refresh:SetPoint("TOPRIGHT", -PAD, -PAD)

	local top = -PAD - CONTROL_H - GAP - 12
	local footerH = PAD + CONTROL_H + PAD
	tbl = SC.Table.New(panel, "SynastriaCompanionFriends", width - 2 * PAD, height + top - footerH, {
		columns = COLUMNS, rowH = 20, cell = cell, tooltip = tooltip, onClick = onClick, checked = checked,
		onCheck = onCheck,
		onSort = function(key, desc)
			state.sort, state.desc = key, desc
			render()
		end,
	})
	tbl.isSelected = function(row) return row.relation == "You" end
	tbl.frame:SetPoint("TOPLEFT", PAD, top)
	tbl:SetSort(state.sort, state.desc)
	panel.table = tbl

	panel.status = S.Text(panel, "small")
	panel.status:SetPoint("LEFT", panel, "BOTTOMLEFT", PAD, PAD + CONTROL_H / 2)

	panel.shareLabel = S.Text(panel, "small")
	panel.shareLabel:SetPoint("RIGHT", panel, "BOTTOMRIGHT", -PAD, PAD + CONTROL_H / 2)
	panel.shareLabel:SetText("Share My Attunes")
	panel.share = S.Check(panel, nil, function()
		Friends.SetShare(not SC.db.share)
	end)
	panel.share:SetPoint("RIGHT", panel.shareLabel, "LEFT", -6, 0)
	panel.share:HookScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_TOP")
		GameTooltip:AddLine("Share My Attunes", 1, 1, 1)
		GameTooltip:AddLine("Lets friends see your attune counts and which items you still need.", nil, nil, nil, true)
		GameTooltip:Show()
	end)
	panel.share:HookScript("OnLeave", function() GameTooltip:Hide() end)

	panel.askLabel = S.Text(panel, "small")
	panel.askLabel:SetPoint("RIGHT", panel.share, "LEFT", -16, 0)
	panel.askLabel:SetText("Ask Who Needs Items")
	panel.ask = S.Check(panel, nil, function()
		Friends.SetAskItems(not SC.db.askItems)
	end)
	panel.ask:SetPoint("RIGHT", panel.askLabel, "LEFT", -6, 0)
	panel.ask:HookScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_TOP")
		GameTooltip:AddLine("Ask Who Needs Items", 1, 1, 1)
		GameTooltip:AddLine("Asks online friends who still needs an item you hover, and lists them on its tooltip.",
			nil, nil, nil, true)
		GameTooltip:Show()
	end)
	panel.ask:HookScript("OnLeave", function() GameTooltip:Hide() end)

	-- in a small window the two boxes go behind a button; a row's tooltip has the counts of the columns left out
	panel.options = S.Popover(panel, "Options", 84, { up = true, tooltip = "What you share and ask for." })
	panel.options:SetPoint("BOTTOMRIGHT", -PAD, PAD)
	panel.options:Hide()
	function panel.fit(w, h)
		local class = SC.Window.WidthClass(w)
		if class ~= panel.class then
			panel.class = class
			SC.Window.FitColumns(tbl, class, { "tf", "wf", "lf" }, { "relation", "char", "seen" })
			panel.options:Give(panel)
			if class == "small" then
				panel.shareLabel:Hide()
				panel.askLabel:Hide()
				panel.options:Take({ { panel.ask, label = "Ask Who Needs Items", own = true },
					{ panel.share, label = "Share My Attunes", own = true } })
				panel.options:Show()
			else
				panel.shareLabel:Show()
				panel.askLabel:Show()
				panel.options:Hide()
				panel.share:ClearAllPoints()
				panel.share:SetPoint("RIGHT", panel.shareLabel, "LEFT", -6, 0)
				panel.ask:ClearAllPoints()
				panel.ask:SetPoint("RIGHT", panel.askLabel, "LEFT", -6, 0)
			end
		end
		tbl:SetSize(w - 2 * PAD, h + top - footerH)
	end
	panel.fit(width, height)

	Friends.onChange = function()
		if panel:IsVisible() then render() end
	end
	return panel
end

local function show()
	Friends.Status()
	render()
end

SC.Window.AddScreen({
	key = "friends",
	label = "Friends",
	icon = "Interface\\Icons\\INV_Misc_GroupLooking",
	create = create,
	show = show,
})
