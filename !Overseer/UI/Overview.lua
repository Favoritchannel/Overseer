local _, ns = ...
local K, L, O, A = ns.Kit, ns.L, ns.Owner, ns.Addons
local W = ns.Window

-- Landing page: summary cards that link to the other pages.
local page = { id = "overview", icon = "tower" }
local GAP = 12
local fps, share, top, map, graphics, journal

local function smallCard(parent, index, icon)
	local width = (W.PAGE_WIDTH - 2 * GAP) / 3
	local card = K.Card(parent)
	card:SetSize(width, 200)
	card:SetPoint("TOPLEFT", (index - 1) * (width + GAP), -294)
	card.icon = K.Icon(card, icon, 50)
	card.icon:SetPoint("TOPLEFT", 14, -14)
	card.title = K.Text(card, "name", nil, width - 88)
	card.title:SetPoint("LEFT", card.icon, "RIGHT", 10, 0)
	card.text = K.Text(card, "plain", nil, width - 32)
	card.text:SetPoint("TOPLEFT", 16, -76)
	return card
end

function page.Build(parent)
	local half = (W.PAGE_WIDTH - GAP) / 2

	local who = K.Card(parent)
	who:SetSize(half, 226)
	who:SetPoint("TOPLEFT", 0, -56)
	local icon = K.Icon(who, "lens", 72)
	icon:SetPoint("TOPLEFT", 16, -16)
	local title = K.Text(who, "head", L.WHO_TITLE, half - 122)
	title:SetPoint("LEFT", icon, "RIGHT", 14, 0)
	local text = K.Text(who, "plain", L.WHO_TEXT, half - 36)
	text:SetPoint("TOPLEFT", 18, -104)
	local point = K.Button(who, L.WHO_BUTTON, ns.Pointer.Start, true)
	point:SetPoint("BOTTOMLEFT", 18, 16)

	local cost = K.Card(parent)
	cost:SetSize(half, 226)
	cost:SetPoint("TOPLEFT", half + GAP, -56)
	K.Icon(cost, "gauge", 50):SetPoint("TOPLEFT", 16, -14)
	fps = K.Text(cost, "huge")
	fps:SetPoint("TOPLEFT", 76, -18)
	local unit = K.Text(cost, "soft", L.FPS_NOW)
	unit:SetPoint("LEFT", fps, "RIGHT", 7, -1)
	share = K.Text(cost, "soft", nil, half - 96)
	share:SetPoint("TOPLEFT", 76, -42)
	top = {}
	for i = 1, 3 do
		local row = CreateFrame("Button", nil, cost)
		row:SetSize(half - 28, 30)
		row:SetPoint("TOPLEFT", 14, -76 - (i - 1) * 32)
		row.icon = row:CreateTexture(nil, "ARTWORK")
		row.icon:SetSize(20, 20)
		row.icon:SetPoint("LEFT", 4, 0)
		row.back = K.Surface(row, "row")
		row.back:SetVertexColor(1, 0.80, 0.40)
		row.back:SetAlpha(0)
		row:SetScript("OnEnter", function(self) self.back:SetAlpha(0.08) end)
		row:SetScript("OnLeave", function(self) self.back:SetAlpha(0) end)
		row.text = K.Text(row, "plain", nil, half - 196)
		row.text:SetPoint("LEFT", 32, 0)
		row.bar = K.Bar(row, 66, 6)
		row.bar:SetPoint("RIGHT", -60, 0)
		row.cost = K.Text(row, "soft")
		row.cost:SetPoint("RIGHT", -4, 0)
		row:SetScript("OnClick", function(self) W.OpenAddon(self.family.name) end)
		top[i] = row
	end
	local all = K.Button(cost, L.COST_BUTTON, function()
		ns.AddonsPage.sort = "cost"
		W.Go("addons")
	end)
	all:SetPoint("BOTTOMLEFT", 16, 16)

	map = smallCard(parent, 1, "compass")
	map.button = K.Button(map, "", function()
		if ns.Collector.IsOn() then W.Go("minimap") else ns.Collector.SetOn(true) end
	end)
	map.button:SetPoint("BOTTOMLEFT", 16, 14)
	graphics = smallCard(parent, 2, "crystal")
	graphics.button = K.Button(graphics, "", function()
		if ns.Graphics.Active() then W.Go("graphics") else ns.Graphics.SetAll("auto") end
	end)
	graphics.button:SetPoint("BOTTOMLEFT", 16, 14)
	journal = smallCard(parent, 3, "scroll")
	journal.button = K.Button(journal, L.JOURNAL_BUTTON, function() W.Go("journal") end)
	journal.button:SetPoint("BOTTOMLEFT", 16, 14)

	local hunt = K.Card(parent)
	hunt:SetSize(W.PAGE_WIDTH, 100)
	hunt:SetPoint("TOPLEFT", 0, -506)
	K.Icon(hunt, "target", 62):SetPoint("LEFT", 16, 0)
	local huntTitle = K.Text(hunt, "name", L.HUNT_TITLE, 360)
	huntTitle:SetPoint("TOPLEFT", 94, -24)
	local huntText = K.Text(hunt, "plain", L.HUNT_TIP, 370)
	huntText:SetPoint("TOPLEFT", huntTitle, "BOTTOMLEFT", 0, -6)
	local start = K.Button(hunt, L.HUNT, function() ns.AddonsPage.AskHunt() end)
	start:SetPoint("RIGHT", -18, 0)
end

function page.Refresh()
	local frame = A.FrameTime()
	fps:SetText(frame > 0 and math.floor(1000 / frame + 0.5) or "-")
	local addons = A.TotalCost(true)
	if frame > 0 and addons > 0 then
		share:SetText(L.COST_SHARE:format(ns.Number(addons, 1), ns.Number(frame, 1), math.floor(addons / frame * 100 + 0.5)))
	else
		share:SetText(A.CanMeasure() and L.COST_WAIT or L.COST_OFF)
	end
	local list = A.Top(3)
	for i, row in ipairs(top) do
		local entry = list[i]
		row:SetShown(entry ~= nil)
		if entry then
			local other = row.family ~= entry.family
			row.family = entry.family
			O.SetIcon(row.icon, entry.family.name)
			row.text:SetText(ns.ShortTitle(entry.family.title, 44))
			row.cost:SetText(frame > 0 and ns.Number(entry.cost / frame * 100, 1) .. "%" or "")
			row.bar:SetShare(entry.cost / math.max(list[1].cost, 0.01), ns.AddonsPage.CostColor(entry.cost), other)
		end
	end

	local count = #ns.Collector.InDrawer()
	local loose = ns.Collector.CountAtMap()
	if ns.Collector.IsOn() then
		map.title:SetText(L.MAP_DONE)
		map.text:SetText((ns.db.buttons.hover and L.MAP_DONE_TEXT or L.MAP_DONE_CLICK):format(ns.Count(count, "BUTTONS")))
		map.button:SetLabel(L.SET_UP)
	elseif loose == 0 and not ns.Collector.taken then
		map.title:SetText(L.MAP_CLEAN)
		map.text:SetText(L.NO_BUTTONS)
	else
		map.title:SetText(L.PAGE_MINIMAP .. "\n" .. ns.Count(loose, "BUTTONS"))
		map.text:SetText(ns.Collector.taken and L.MAP_TAKEN:format(O.Title(ns.Collector.taken)) or L.MAP_TEXT)
		map.button:SetLabel(L.MAP_BUTTON)
	end
	map.button:SetShown(ns.Collector.IsOn() or loose > 0)

	local active = ns.Graphics.Active()
	graphics.title:SetText(active and L.GRAPHICS_ON or L.GRAPHICS_TITLE)
	graphics.text:SetText(active and ns.GraphicsPage.Status(true) or L.GRAPHICS_TEXT)
	graphics.button:SetLabel(active and L.MORE or L.GRAPHICS_BUTTON)

	local J = ns.Journal
	local errors, settings = J.CountErrors(), J.CountKind("setting")
	journal.title:SetText(L.JOURNAL_TITLE)
	local lines = {}
	if errors > 0 then lines[#lines + 1] = K.Tint(K.BAD, ns.Count(errors, "ERRORS")) end
	if settings > 0 then lines[#lines + 1] = K.Tint(K.WARN, L.CHANGED_BY_ADDONS:format(ns.Count(settings, "SETTINGS"))) end
	if #lines == 0 then lines[1] = K.Tint(K.GOOD, L.ALL_CALM) end
	local sounds, chat = J.CountKind("sound"), J.CountKind("chat")
	if sounds > 0 then lines[#lines + 1] = L.JOURNAL_SOUNDS:format(sounds) end
	if chat > 0 then lines[#lines + 1] = L.JOURNAL_CHAT:format(chat) end
	journal.text:SetText(table.concat(lines, "\n"))
end

W.AddPage(page)
