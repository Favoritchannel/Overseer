local _, ns = ...
local K, L = ns.Kit, ns.L
local W = ns.Window

-- Options of the addon itself. Goal, button states etc. are on their own pages.
local page = { id = "settings", icon = "cog" }

local GAP, ROW, HEAD, FOOT = 12, 40, 50, 18
local HALF = (W.PAGE_WIDTH - GAP) / 2
local SIZES = { 0.8, 0.9, 1, 1.15, 1.3 }
local controls

local function group(parent, column, y, rows, title)
	local card = K.Card(parent)
	card:SetSize(HALF, HEAD + rows * ROW + FOOT)
	card:SetPoint("TOPLEFT", (column - 1) * (HALF + GAP), -y)
	K.Text(card, "head", title, HALF - 32):SetPoint("TOPLEFT", 16, -16)
	card.rows = 0
	return card
end

local function nextLine(card)
	card.rows = card.rows + 1
	return -HEAD - (card.rows - 0.5) * ROW
end

local function switch(card, label, tip, get, set)
	local line = K.SwitchLine(card, label, get, set, HALF - 32)
	line.tipTitle, line.tipText = tip and label, tip
	line:SetPoint("LEFT", card, "TOPLEFT", 16, nextLine(card))
	controls[#controls + 1] = line.switch
end

local function choice(card, label, tip, items)
	local y = nextLine(card)
	K.Text(card, "plain", label, HALF - 216):SetPoint("LEFT", card, "TOPLEFT", 16, y)
	local field = K.Choice(card, 176, items)
	field.tipTitle, field.tipText = tip and label, tip
	field:SetPoint("RIGHT", card, "TOPRIGHT", -12, y)
	controls[#controls + 1] = field
end

local function sizes(list, get, set)
	return function()
		local items = {}
		for i, size in ipairs(list) do
			items[i] = { text = ("%d%%"):format(size * 100 + 0.5), checked = get() == size, func = function() set(size) end }
		end
		return items
	end
end

local function languages()
	local items = { { text = L.LANG_AUTO, checked = ns.db.lang == "auto", func = function() ns.ChangeLanguage("auto") end } }
	for _, item in ipairs(ns.LANGUAGES) do
		-- Only the game font covers every script.
		items[#items + 1] = { text = item[2], font = ns.FONTS[1], checked = ns.db.lang == item[1], func = function() ns.ChangeLanguage(item[1]) end }
	end
	return items
end

-- Each font is listed in itself.
local function fonts()
	local items = {}
	for i, item in ipairs(ns.FontsFor(ns.lang)) do
		items[i] = { text = item.name, font = item, checked = ns.Font() == item, func = function() ns.ChangeFont(item.id) end }
	end
	return items
end

local function badges()
	local items = {}
	for i, id in ipairs({ "all", "error", "never" }) do
		items[i] = { text = L["BADGE_" .. id], checked = ns.db.map.badge == id, func = function()
			ns.db.map.badge = id
			-- Counted under the old filter.
			ns.Journal.MarkSeen()
			W.Refresh()
		end }
	end
	return items
end

local function putBack()
	local db = ns.db
	db.window.x, db.window.y, db.map.x, db.map.y, db.meter.x, db.meter.y = nil, nil, nil, nil, nil, nil
	db.map.angle = ns.DEFAULTS.map.angle
	db.bag.x, db.bag.y, db.bag.angle = nil, nil, nil
	W.Layout()
	ns.MapButton.Place()
	ns.Meter.Layout()
end

----------------------------------------------------------------------------------------------------
-- Key for the pointer
----------------------------------------------------------------------------------------------------

local ACTION = "OVERSEER_POINT"
local keyField

local function bind(key)
	if ns.InCombat() then return ns.Print(L.NOT_IN_COMBAT) end
	local old = { GetBindingKey(ACTION) }
	-- The client refuses some keys. Keep the old one then.
	if key and not SetBinding(key, ACTION) then return end
	for _, unused in ipairs(old) do
		if unused ~= key then SetBinding(unused) end
	end
	SaveBindings(GetCurrentBindingSet())
	keyField:Refresh()
end

local listen

local function onKey(_, input)
	local key = GetConvertedKeyOrButton(input)
	if key == "ESCAPE" then return listen(false) end
	-- Modifiers alone.
	if IsKeyPressIgnoredForBinding(key) then return end
	listen(false)
	key = CreateKeyChordStringUsingMetaKeyState(key)
	local used = GetBindingAction(key)
	if used == "" or used == ACTION then return bind(key) end
	K.Ask(L.BIND_POINT, L.KEY_TAKEN:format(GetBindingText(key), GetBindingName(used)), L.SAVE, function() bind(key) end)
end

function listen(on)
	keyField.listening = on
	keyField:EnableKeyboard(on)
	keyField:SetScript("OnKeyDown", on and onKey or nil)
	keyField:Refresh()
end

local function onKeyField(_, button)
	if button == "RightButton" then
		listen(false)
		bind(nil)
	elseif button == "LeftButton" then
		if ns.InCombat() then return ns.Print(L.NOT_IN_COMBAT) end
		listen(not keyField.listening)
	elseif keyField.listening then
		onKey(nil, button)
	end
end

local function buildKey(card)
	local y = nextLine(card)
	K.Text(card, "plain", L.BIND_POINT, HALF - 216):SetPoint("LEFT", card, "TOPLEFT", 16, y)
	keyField = K.Button(card, "", function() end)
	keyField.minWidth = 176
	keyField.tipTitle, keyField.tipText = L.BIND_POINT, L.KEY_TIP .. "\n" .. L.KEY_HOW
	keyField:RegisterForClicks("AnyUp")
	keyField:HookScript("OnClick", onKeyField)
	keyField:SetScript("OnHide", function(self) if self.listening then listen(false) end end)
	keyField:SetPoint("RIGHT", card, "TOPRIGHT", -12, y)
	function keyField:Refresh()
		local key = GetBindingKey(ACTION)
		self:SetLabel(self.listening and L.KEY_PRESS or key and GetBindingText(key) or L.NO_KEY)
	end
	controls[#controls + 1] = keyField
end

ns.On("PLAYER_REGEN_DISABLED", function()
	if keyField and keyField.listening then listen(false) end
end)

function page.Build(parent)
	controls = {}
	local db = ns.db

	local look = group(parent, 1, 56, 5, L.GROUP_LOOK)
	choice(look, L.LANGUAGE, nil, languages)
	choice(look, L.FONT, L.FONT_TIP, fonts)
	choice(look, L.WINDOW_SIZE, nil, sizes(SIZES, function() return db.window.scale end, function(size)
		db.window.scale = size
		W.Layout()
		W.Refresh()
	end))
	switch(look, L.MOTION, L.MOTION_TIP, function() return db.motion end, function(on) db.motion = on end)
	buildKey(look)

	local screen = group(parent, 2, 56, 6, L.GROUP_SCREEN)
	switch(screen, L.OWN_BUTTON, L.OWN_BUTTON_TIP, function() return db.map.shown end, ns.MapButton.Show)
	switch(screen, L.BAG_BUTTON, L.BAG_TIP, function() return db.bag.shown and db.buttons.gather end, ns.MapButton.ShowBag)
	choice(screen, L.BADGE, L.BADGE_TIP, badges)
	switch(screen, L.FIGHT_USE, L.FIGHT_USE_TIP, function() return db.window.stays end, function(on) db.window.stays = on end)
	switch(screen, L.UPDATE_WATCH, L.UPDATE_TIP, function() return db.updates end, ns.Version.SetOn)
	local back = K.Button(screen, L.PUT_BACK, putBack)
	back.tipTitle, back.tipText = L.PUT_BACK, L.PUT_BACK_TIP
	back:SetPoint("LEFT", screen, "TOPLEFT", 14, nextLine(screen))

	local second = 56 + HEAD + 5 * ROW + FOOT + GAP
	local meter = group(parent, 1, second, 4, L.METER)
	switch(meter, L.METER_ON, nil, function() return db.meter.on end, ns.Meter.Show)
	switch(meter, L.METER_GRAPH, nil, function() return db.meter.graph end, function(on) ns.Meter.Set("graph", on) end)
	switch(meter, L.METER_LOCK, nil, function() return db.meter.locked end, function(on) ns.Meter.Set("locked", on) end)
	choice(meter, L.METER_SIZE, nil, sizes(ns.Meter.SIZES, function() return db.meter.scale end, function(size) ns.Meter.Set("scale", size) end))

	local journal = group(parent, 2, second + ROW, 3, L.PAGE_JOURNAL)
	switch(journal, L.WATCH_SOUND, L.WATCH_SOUND_TIP, function() return db.watch.sound end, function(on) db.watch.sound = on end)
	switch(journal, L.WATCH_CHAT, L.WATCH_CHAT_TIP, function() return db.watch.chat end, function(on) db.watch.chat = on end)
end

function page.Refresh()
	for _, control in ipairs(controls) do control:Refresh() end
end

W.AddPage(page)
