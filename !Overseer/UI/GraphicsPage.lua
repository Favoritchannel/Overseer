local _, ns = ...
local K, L, G, P, U = ns.Kit, ns.L, ns.Graphics, ns.Places, ns.Auto
local W = ns.Window

-- Presets, one row per kind of place, and two subviews: custom values and learned places.
local page = { id = "graphics", icon = "crystal", view = "main" }
ns.GraphicsPage = page

local ICONS = { world = "hills", town = "hills", city = "castle", dungeon = "portal", raid = "skull", pvp = "swords" }
local MODES = { "auto", "own", "half", "light", "custom" }
local GOALS = { 30, 45, 60, 75, 90, 120, 144, 165 }

local views = {}
local here, ready, goal, rows, notice, hand, places, foot

local function round(value)
	return math.floor(value + 0.5)
end

local function placeName(key, learned)
	if key == "world" then return L.KIND_world end
	return learned.name or L["KIND_" .. (learned.kind or "world")]
end

local function why(learned)
	if not learned or not learned.why then return L.WHY_new end
	local short = learned.why == "helps" and U.Short(learned)
	if short then return L.WHY_short:format(ns.db.goal, round(short)) end
	return L["WHY_" .. learned.why]:format(U.Goal())
end

local function learnedHere()
	return ns.db.learned[P.kind == "town" and not (ns.db.learned[P.key] or {}).busy and "world" or P.key]
end

-- Current level and the reason for it.
function page.Status(named)
	if G.rival then return L.RIVAL:format(ns.Owner.Title(G.rival)) end
	local mode = G.Mode(P.kind, P.key)
	local name = P.name or L["KIND_" .. P.kind]
	local text = (named and L.STATUS:format(name, L["LEVEL_" .. G.level])) or L.NOW:format(L["LEVEL_" .. G.level])
	if mode == "auto" then text = text .. "\n" .. K.Tint(K.SOFT, why(learnedHere())) end
	return text
end

local function verdict(result)
	if result.away then return K.Tint(K.WARN, L.TEST_AWAY) end
	local own, light = round(result.own), round(result.light)
	if result.capped then return K.Tint(K.GOOD, L.TEST_CAPPED:format(own)) end
	local both, goal = L.TEST_BOTH:format(own, light) .. " ", U.Goal()
	if result.gain >= 0.10 then
		local text = K.Tint(K.GOOD, both .. L.TEST_HELPS:format(round(result.gain * 100)))
		return U.IsEnough(result.light) and text or text .. " " .. K.Tint(K.WARN, L.WHY_short:format(goal, light))
	end
	if U.IsEnough(result.own) then return K.Tint(K.GOOD, both .. L.WHY_enough:format(goal)) end
	local text = K.Tint(K.WARN, both .. L.TEST_USELESS)
	if result.open then return text .. " " .. L.TEST_OPEN end
	if result.addons > 0 then
		text = text .. " " .. L.TEST_ADDONS:format(ns.Number(result.addons, 1), ns.Number(1000 / result.own, 1))
	end
	return text
end

local function show(view)
	page.view = view
	for id, frame in pairs(views) do
		if id == view then K.FadeIn(frame, 0.2) else frame:Hide() end
	end
	page.Refresh()
end

page.Show = show

-- Console commands that restore the settings without the addon.
local function restoreLines()
	local lines = {}
	for _, setting in ipairs(G.SETTINGS) do
		for _, prefix in ipairs({ "graphics", "raidGraphics" }) do
			local value = G.Own(prefix .. setting.id)
			if value then lines[#lines + 1] = ("/console %s %d"):format(prefix .. setting.id, value) end
		end
	end
	K.Copy(L.RESTORE, table.concat(lines, "\n"))
end

----------------------------------------------------------------------------------------------------
-- Main view
----------------------------------------------------------------------------------------------------

local function modeItems(kind)
	local items = {}
	for _, mode in ipairs(MODES) do
		items[#items + 1] = { text = L["MODE_" .. mode], note = L["MODE_NOTE_" .. mode], checked = ns.db.mode[kind] == mode, func = function()
			G.SetMode(kind, mode)
			if mode == "custom" then
				page.hand = kind
				show("hand")
			end
		end }
	end
	return items
end

local function chooseReady(id)
	if id == "auto" or id == "own" then
		G.SetAll(id)
		return
	end
	for _, preset in ipairs(G.PRESETS) do
		if preset.id == id then G.ApplyPreset(preset) end
	end
end

local function currentReady()
	for _, id in ipairs({ "auto", "own" }) do
		local all = true
		for _, kind in ipairs(P.KINDS) do all = all and ns.db.mode[kind] == id end
		if all then return id end
	end
	for _, preset in ipairs(G.PRESETS) do
		if G.IsPreset(preset) then return preset.id end
	end
end

-- Any per-place override that differs from its kind?
local function hasExceptions()
	for key, learned in pairs(ns.db.learned) do
		if learned.mode and learned.mode ~= ns.db.mode[G.ModeKind(learned.kind, key)] then return true end
	end
	return false
end

local function readyNote(id)
	return L["READY_NOTE_" .. id]:format(ns.db.goal)
end

-- Rival, FPS cap and unreachable goal come before the preset description.
local function noteText()
	if G.rival then return K.Tint(K.WARN, L.RIVAL_NOTE:format(ns.Owner.Title(G.rival))) end
	local id = currentReady()
	if G.Mode(P.kind, P.key) == "auto" then
		if U.Goal() < ns.db.goal then return K.Tint(K.WARN, L.GOAL_CAPPED:format(ns.db.goal, U.Goal())) end
		local short = U.Short(learnedHere())
		local text = G.IsOpen(P.kind) and L.GOAL_SHORT_OPEN or L.GOAL_SHORT
		if short then return K.Tint(K.WARN, text:format(ns.db.goal, round(short))) end
	end
	return readyNote(id and not hasExceptions() and id or "mix")
end

local function test()
	if G.trial then
		U.StopTrial()
	elseif ns.InCombat() then
		ns.Print(L.NOT_IN_COMBAT)
	elseif U.StartTrial() then
		-- Fold the window so the user can face the busy spot.
		W.StepAside("trial", L.TEST_RUNNING, U.TrialSeconds())
	else
		W.Open("graphics")
	end
end
page.Test = test

local function buildHere(parent)
	here = K.Card(parent)
	here:SetSize(W.PAGE_WIDTH, 128)
	here:SetPoint("TOPLEFT", 0, -56)
	here.icon = K.Icon(here, "hills", 68)
	here.icon:SetPoint("TOPLEFT", 16, -18)
	here.title = K.Text(here, "head", nil, 350)
	here.title:SetPoint("TOPLEFT", 98, -18)
	here.text = K.Text(here, "plain", nil, 370)
	here.text:SetPoint("TOPLEFT", here.title, "BOTTOMLEFT", 0, -6)
	here.button = K.Button(here, L.TEST_PLACE, test, true)
	here.button:SetPoint("TOPRIGHT", -16, -20)
	here.button.tipTitle, here.button.tipText = L.TEST_PLACE, L.TEST_TIP:format(round(U.TrialSeconds()))
	here.bar = K.Bar(here, 170, 6)
	here.bar:SetPoint("TOPRIGHT", -18, -66)
	here.bar:Hide()
	here.who = K.Button(here, L.COST_BUTTON, function()
		ns.AddonsPage.sort = "cost"
		W.Go("addons")
	end)
	here.who:SetPoint("BOTTOMRIGHT", -16, 16)
	here.keep = K.Button(here, L.KEEP_LIGHT, function() G.SetPlaceMode(P.key, "light") end, true)
	here.keep:SetPoint("BOTTOMRIGHT", -16, 16)
end

local function buildMain(parent)
	buildHere(parent)

	local label = K.Text(parent, "body", L.READY_TITLE, 420)
	label:SetTextColor(unpack(K.GOLD))
	label:SetPoint("TOPLEFT", 2, -200)
	goal = K.Choice(parent, 170, function()
		local items, best = {}, U.Best()
		for _, fps in ipairs(GOALS) do
			local note = best and fps > best / 0.95 and L.GOAL_ABOVE:format(round(best)) or nil
			items[#items + 1] = { text = L.GOAL:format(fps), note = note, checked = ns.db.goal == fps, func = function() U.SetGoal(fps) end }
		end
		return items
	end)
	goal.tipTitle, goal.tipText = L.GOAL_TITLE, L.GOAL_TIP
	goal:SetPoint("TOPRIGHT", 0, -193)
	local presets = {}
	for i, id in ipairs({ "auto", "looks", "balance", "frames", "own" }) do
		presets[i] = { id = id, text = id == "own" and L.MODE_own or L["READY_" .. id], tip = function() return readyNote(id) end }
	end
	ready = K.Segments(parent, W.PAGE_WIDTH, presets, chooseReady)
	ready:SetPoint("TOPLEFT", 0, -230)
	notice = K.Text(parent, "soft", nil, W.PAGE_WIDTH - 8)
	notice:SetPoint("TOPLEFT", 4, -270)

	rows = {}
	for i, kind in ipairs(P.KINDS) do
		local row = K.Card(parent)
		row:SetSize(W.PAGE_WIDTH, 50)
		row:SetPoint("TOPLEFT", 0, -308 - (i - 1) * 52)
		K.Icon(row, ICONS[kind], 36):SetPoint("LEFT", 12, 0)
		local title = K.Text(row, "plain", L["KIND_" .. kind], 150)
		title:SetPoint("LEFT", 60, 0)
		row.text = K.Text(row, "soft", nil, 220)
		row.text:SetPoint("LEFT", 218, 0)
		row.choice = K.Choice(row, 186, function() return modeItems(kind) end)
		row.choice:SetPoint("RIGHT", -12, 0)
		row.edit = K.SignButton(row, "sliders", L.HAND_TITLE:format(L["KIND_" .. kind]), function()
			page.hand = kind
			show("hand")
		end)
		row.edit:SetPoint("RIGHT", row.choice, "LEFT", -6, 0)
		rows[kind] = row
	end

	foot = {}
	foot.places = K.Button(parent, "", function() show("places") end)
	foot.places:SetPoint("BOTTOMLEFT", 0, 8)
	foot.meter = K.SwitchLine(parent, L.METER, function() return ns.db.meter.on end, function(on) ns.Meter.Show(on) end, 200)
	foot.meter:SetPoint("BOTTOM", 10, 9)
	foot.restore = K.Button(parent, L.RESTORE, restoreLines)
	foot.restore.tipTitle, foot.restore.tipText = L.RESTORE, L.RESTORE_TIP
	foot.restore:SetPoint("BOTTOMRIGHT", 0, 8)
end

local function describeKind(kind)
	local mode = ns.db.mode[kind]
	if mode ~= "auto" then return L["MODE_NOTE_" .. mode] end
	local learned, n = kind == "world" and ns.db.learned.world, 0
	if learned and learned.why then return why(learned) end
	for _, place in pairs(ns.db.learned) do
		if place.kind == kind and place.why then n = n + 1 end
	end
	return n > 0 and L.LEARNED:format(ns.Count(n, "PLACES")) or L.WHY_new
end

local function refreshMain()
	local trial = G.trial
	K.SetIcon(here.icon, ICONS[P.kind])
	here.title:SetText(P.name or L["KIND_" .. P.kind])
	here.bar:SetShown(trial ~= nil)
	here.button:SetLabel(trial and L.TEST_STOP or L.TEST_PLACE)
	here.button:SetUsable(G.rival == nil)
	local last = U.last
	local mine = last and last.key == P.key
	if trial then
		local done = (GetTime() - trial.startedAt) / U.TrialSeconds()
		here.bar:SetShare(done)
		here.text:SetText(L.TEST_RUNNING)
	elseif mine then
		here.text:SetText(verdict(last))
	else
		here.text:SetText(page.Status() .. (G.Active() and "" or "\n" .. here.button.tipText))
	end
	here.who:SetShown(not trial and mine and not last.capped and last.gain < 0.10 and last.addons > 0)
	here.keep:SetShown(not trial and mine and not last.capped and last.gain >= 0.10 and G.Mode(P.kind, P.key) ~= "light")

	goal:Refresh()
	ready:Pick(currentReady())
	notice:SetText(noteText())
	for kind, row in pairs(rows) do
		row.choice:Refresh()
		row.text:SetText(describeKind(kind))
		row.edit:SetShown(ns.db.mode[kind] == "custom")
	end
	local n = 0
	for _ in pairs(ns.db.learned) do n = n + 1 end
	foot.places:SetLabel(L.PLACES_BUTTON:format(n))
	foot.places:SetUsable(n > 0)
	foot.meter.switch:Refresh()
end

----------------------------------------------------------------------------------------------------
-- Custom values
----------------------------------------------------------------------------------------------------

local function backButton(parent)
	local b = K.Button(parent, L.BACK, function() show("main") end)
	b:SetPoint("TOPLEFT", 0, -56)
	return b
end

local function handItems(setting)
	local cvar = "graphics" .. setting.id
	local own = G.Own(cvar) or 0
	local custom = ns.db.custom[page.hand] or {}
	local items = { { text = L.HAND_OWN:format(own), checked = custom[setting.id] == nil, func = function() G.SetCustom(page.hand, setting.id, nil) end } }
	for value = own - 1, G.Lightest({ cvar = cvar, setting = setting, raid = false }), -1 do
		items[#items + 1] = { text = L.HAND_LOWER:format(value), checked = custom[setting.id] == value, func = function() G.SetCustom(page.hand, setting.id, value) end }
	end
	return items
end

local function buildHand(parent)
	local back = backButton(parent)
	hand = { rows = {} }
	hand.title = K.Text(parent, "head", nil, 520)
	hand.title:SetPoint("LEFT", back, "RIGHT", 14, 0)
	hand.note = K.Text(parent, "soft", L.HAND_NOTE, W.PAGE_WIDTH - 4)
	hand.note:SetPoint("TOPLEFT", 2, -98)
	local half = (W.PAGE_WIDTH - 12) / 2
	for i, setting in ipairs(G.SETTINGS) do
		local row = K.Card(parent)
		row:SetSize(half, 60)
		row:SetPoint("TOPLEFT", ((i - 1) % 2) * (half + 12), -136 - math.floor((i - 1) / 2) * 64)
		row.text = K.Text(row, "plain", L["SET_" .. setting.id], half - 192)
		row.text:SetPoint("LEFT", 16, 0)
		row.choice = K.Choice(row, 156, function() return handItems(setting) end)
		row.choice:SetPoint("RIGHT", -10, 0)
		if setting.screen then row.choice.tipTitle, row.choice.tipText = L["SET_" .. setting.id], L.HAND_BLINKS end
		hand.rows[i] = row
	end
end

local function refreshHand()
	hand.title:SetText(L.HAND_TITLE:format(L["KIND_" .. page.hand]))
	for _, row in ipairs(hand.rows) do row.choice:Refresh() end
end

----------------------------------------------------------------------------------------------------
-- Learned places
----------------------------------------------------------------------------------------------------

local function buildPlaceRow(row)
	row.back = K.Surface(row, "row")
	row.back:SetVertexColor(1, 0.80, 0.40, 0.06)
	row.back:SetPoint("BOTTOMRIGHT", row, "BOTTOMRIGHT", 4, 4)
	row.icon = K.Icon(row, nil, 36)
	row.icon:SetPoint("LEFT", 8, 0)
	row.title = K.Text(row, "plain", nil, 380)
	row.title:SetPoint("TOPLEFT", 56, -9)
	row.sub = K.Text(row, "soft", nil, 380)
	row.sub:SetPoint("TOPLEFT", 56, -28)
	row.forget = K.SignButton(row, "trash", L.FORGET, function()
		U.Forget(row.item.key)
		page.Refresh()
	end)
	row.forget:SetPoint("RIGHT", -6, 0)
	row.choice = K.Choice(row, 176, function()
		local items = {}
		-- Rows are recycled; keep the item.
		local item = row.item
		if not item then return items end
		local mode = item.learned.mode
		items[1] = { text = L.PLACE_FOLLOW, checked = mode == nil, func = function() G.SetPlaceMode(item.key, nil) end }
		for _, id in ipairs({ "auto", "own", "half", "light" }) do
			items[#items + 1] = { text = L["MODE_" .. id], checked = mode == id, func = function() G.SetPlaceMode(item.key, id) end }
		end
		return items
	end)
	row.choice:SetPoint("RIGHT", row.forget, "LEFT", -8, 0)
end

local function bindPlaceRow(row, item)
	local learned = item.learned
	K.SetIcon(row.icon, (ICONS[learned.kind] or "hills"))
	row.title:SetText(ns.ShortTitle(placeName(item.key, learned), 60))
	local parts = {}
	for _, level in ipairs({ "own", "half", "light" }) do
		if learned[level] and learned[level].n >= 5 then parts[#parts + 1] = L.FPS_AT:format(L["LEVEL_" .. level], round(learned[level].fps)) end
	end
	row.sub:SetText(#parts > 0 and table.concat(parts, ", ") or L.WHY_new)
	row.choice:Refresh()
end

local function buildPlaces(parent)
	local back = backButton(parent)
	places = K.List(parent, 54, buildPlaceRow, bindPlaceRow)
	places:SetPoint("TOPLEFT", 0, -140)
	places:SetPoint("BOTTOMRIGHT", 0, 8)
	local title = K.Text(parent, "head", L.PLACES_TITLE, 480)
	title:SetPoint("LEFT", back, "RIGHT", 14, 0)
	local note = K.Text(parent, "soft", L.PLACES_NOTE, W.PAGE_WIDTH - 4)
	note:SetPoint("TOPLEFT", 2, -98)
end

local function refreshPlaces(live)
	local items = {}
	for key, learned in pairs(ns.db.learned) do items[#items + 1] = { key = key, learned = learned } end
	table.sort(items, function(a, b)
		local x, y = placeName(a.key, a.learned), placeName(b.key, b.learned)
		if x ~= y then return x < y end
		return a.key < b.key
	end)
	if live and places:IsMouseOver() and #places.items > 0 then places:Refresh() else places:SetItems(items) end
end

----------------------------------------------------------------------------------------------------

function page.Build(parent)
	views = {}
	for id, build in pairs({ main = buildMain, hand = buildHand, places = buildPlaces }) do
		local view = CreateFrame("Frame", nil, parent)
		view:SetAllPoints()
		view:Hide()
		build(view)
		views[id] = view
	end
	if page.view == "hand" and not page.hand then page.view = "main" end
	views[page.view]:Show()
end

function page.Refresh(live)
	if page.view == "main" then refreshMain() elseif page.view == "hand" then refreshHand() else refreshPlaces(live) end
end

ns.Listen("TRIAL", function(result)
	-- Reopen the window with the result, but not if combat or a zone change aborted the test.
	local back = false
	if result and not ns.Pointer.active and not ns.Call(GetUIPanel, "center") then
		W.current = W.IsOpen() and W.current or "graphics"
		back = W.Return("trial")
	else
		W.Dismiss("trial")
	end
	if not result or back or W.IsOpen("graphics") then return end
	K.Toast("gauge", result.name or L.TEST_PLACE, verdict(result), L.MORE, function() W.Open("graphics") end, 15)
end)

W.AddPage(page)
