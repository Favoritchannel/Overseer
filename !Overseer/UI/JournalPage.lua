local _, ns = ...
local K, L, O, J = ns.Kit, ns.L, ns.Owner, ns.Journal
local W = ns.Window

-- Session log with an action per entry where one is possible.
local page = { id = "journal", icon = "scroll", filter = "all" }
ns.JournalPage = page

local ROW = 74
local ICONS = { setting = "gear", error = "alarm", blocked = "padlock", sound = "bell", chat = "bubble" }
local list, tabs, rules, empty

function page.Sentence(item)
	if item.kind == "setting" then
		return L.SAY_SETTING:format(J.SettingName(item.what), J.SettingValue(item.old, item.new), J.SettingValue(item.new, item.old))
	elseif item.kind == "sound" then
		return L.SAY_SOUND:format(tostring(item.sound):match("([^\\/]+)$") or "?")
	elseif item.kind == "chat" then
		return L.SAY_CHAT:format(item.text)
	elseif item.kind == "blocked" then
		return L.SAY_BLOCKED:format(item.what)
	end
	return L.SAY_ERROR:format(item.what)
end

local function ago(time)
	local seconds = GetTime() - time
	if seconds < 60 then return L.JUST_NOW end
	if seconds < 3600 then return L.MINUTES_AGO:format(math.floor(seconds / 60)) end
	return L.HOURS_AGO:format(math.floor(seconds / 3600))
end

local function mainAction(item)
	if item.kind == "setting" then
		if ns.db.keep[item.what] then return L.STOP_KEEPING, function() J.StopKeeping(item.what) end end
		return L.KEEP_MINE, function() J.Keep(item) end, L.KEEP_TIP:format(J.SettingValue(item.old, item.new))
	elseif item.kind == "sound" and item.file then
		if ns.db.mute[item.what] then return L.UNMUTE, function() J.Unmute(item.what) end end
		return L.MUTE, function() J.Mute(item) end
	elseif item.kind == "error" then
		return L.COPY, function() K.Copy(L.COPY_ERROR:format(O.Title(item.owner)), item.text) end, L.COPY_TIP
	end
end

local function buildRow(row)
	row.back = K.Surface(row, "row")
	row.back:SetVertexColor(1, 0.80, 0.40)
	row.back:SetAlpha(0)
	row.icon = K.Icon(row, nil, 40)
	row.icon:SetPoint("LEFT", 8, 0)
	row.owner = K.Text(row, "plain")
	row.owner:SetTextColor(unpack(K.GOLD))
	row.when = K.Text(row, "soft")
	row.when:SetTextColor(unpack(K.FAINT))
	row.when:SetPoint("LEFT", row.owner, "RIGHT", 10, 0)
	row.text = K.Text(row, "plain", nil, 440)
	row.text:SetPoint("TOPLEFT", row.owner, "BOTTOMLEFT", 0, -4)
	row.more = K.SignButton(row, "dots", L.MORE, function(self)
		local item = row.item
		local items = {}
		if item.kind == "sound" then items[#items + 1] = { text = L.LISTEN, func = function() J.PlayAgain(item) end } end
		local family = ns.Addons.Family(item.owner)
		if family then
			items[#items + 1] = { text = L.ABOUT_NAMED:format(O.Title(item.owner)), func = function() W.OpenAddon(item.owner) end }
		end
		if O.HasSettings(item.owner) then items[#items + 1] = { text = L.ITS_SETTINGS, func = function() O.OpenSettings(item.owner) end } end
		if family and family.name ~= ns.folder and ns.Addons.IsOn(family.name) then
			items[#items + 1] = { text = L.TURN_OFF, danger = true, func = function()
				ns.Addons.Set(family, false)
				W.OpenAddon(family.name)
			end }
		end
		if item.kind ~= "error" then
			items[#items + 1] = { text = L.COPY, func = function() K.Copy(O.Title(item.owner), page.Sentence(item)) end }
		end
		K.Menu(self, items)
	end)
	row.more:SetPoint("RIGHT", -4, 0)
	row.act = K.Button(row, "", function(self) self.run() end)
	row.act.minWidth = 128
	row.act:SetPoint("RIGHT", row.more, "LEFT", -6, 0)
	row:SetScript("OnEnter", function(self) self.back:SetAlpha(0.07) end)
	row:SetScript("OnLeave", function(self) self.back:SetAlpha(0) end)
end

local function bindRow(row, item)
	K.SetIcon(row.icon, (ICONS[item.kind] or "scroll"))
	row.owner:SetText(ns.ShortTitle(O.Title(item.owner), 48))
	row.when:SetText(ago(item.time) .. (item.count > 1 and "  x" .. item.count or ""))
	local text = ns.Shorten(page.Sentence(item):gsub("%s+", " "), 230)
	if item.lost then text = L.LOST_FIGHT elseif ns.db.keep[item.what] then text = L.KEEPING:format(J.SettingName(item.what), J.KeptValue(item.what)) end
	row.text:SetText(text)
	row.owner:SetPoint("TOPLEFT", 60, -(ROW - row.owner:GetStringHeight() - row.text:GetStringHeight() - 4) / 2)
	local label, run, tipText = mainAction(item)
	row.act:SetShown(label ~= nil)
	if label then
		row.act:SetLabel(label)
		row.act.run = run
		row.act.tipTitle, row.act.tipText = tipText and label, tipText
	end
end

-- Held CVars, muted sounds and hidden frames, each with an undo.
local function ruleItems()
	local items = {}
	for cvar in pairs(ns.db.keep) do
		items[#items + 1] = { text = L.KEEPING:format(J.SettingName(cvar), J.KeptValue(cvar)), note = L.CLICK_TO_END, func = function() J.StopKeeping(cvar) end }
	end
	for sound in pairs(ns.db.mute) do
		items[#items + 1] = { text = L.MUTED:format(sound:match("([^\\/]+)$") or sound), note = L.CLICK_TO_END, func = function() J.Unmute(sound) end }
	end
	for _, entry in ipairs(ns.Pointer.hidden) do
		items[#items + 1] = { text = L.HIDDEN:format(O.Title(entry.owner)), note = L.BRING_BACK, func = function() ns.Pointer.BringBack(entry) end }
	end
	return items
end

function page.ShowNews()
	page.filter = ns.db.map.badge == "error" and "error" or "all"
	if tabs then tabs:Pick(page.filter) end
	W.Open("journal")
end

local TABS = { "all", "error", "setting", "sound", "chat" }

function page.Build(parent)
	local items = {}
	for _, id in ipairs(TABS) do items[#items + 1] = { id = id, text = L["TAB_" .. id:upper()] } end
	tabs = K.Segments(parent, 520, items, function(id)
		page.filter = id
		list:ScrollTo(0, true)
		page.Refresh()
	end)
	tabs:SetPoint("TOPLEFT", 0, -56)
	tabs:Pick(page.filter)
	rules = K.Button(parent, "", function(self) K.Menu(self, ruleItems(), 280) end)
	rules:SetPoint("TOPRIGHT", 0, -57)
	list = K.List(parent, ROW, buildRow, bindRow)
	list:SetPoint("TOPLEFT", 0, -98)
	list:SetPoint("BOTTOMRIGHT", 0, 8)
	empty = CreateFrame("Frame", nil, parent)
	empty:SetSize(360, 150)
	empty:SetPoint("CENTER", 0, -30)
	K.Icon(empty, "scroll", 72):SetPoint("TOP")
	local text = K.Text(empty, "soft", L.JOURNAL_EMPTY, 360)
	text:SetPoint("TOP", 0, -86)
	text:SetJustifyH("CENTER")
end

function page.Refresh(live)
	J.MarkSeen()
	local shown = J.List(page.filter ~= "all" and page.filter or nil)
	if page.filter == "error" then
		for _, item in ipairs(J.List("blocked")) do shown[#shown + 1] = item end
	end
	if live and list:IsMouseOver() and #list.items > 0 then list:Refresh() else list:SetItems(shown) end
	empty:SetShown(#shown == 0)
	local count = { all = #J.items, error = J.CountErrors() }
	for _, id in ipairs(TABS) do
		local n = count[id] or J.CountKind(id)
		tabs:SetText(id, L["TAB_" .. id:upper()] .. (n > 0 and "  " .. n or ""))
	end
	local active = #ruleItems()
	rules:SetShown(active > 0)
	rules:SetLabel(L.MY_RULES:format(active))
end

W.AddPage(page)
