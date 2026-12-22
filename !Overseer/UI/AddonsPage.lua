local folder, ns = ...
local K, L, O, A = ns.Kit, ns.L, ns.Owner, ns.Addons
local W = ns.Window

-- Addon list on the left, details of the selected one on the right.
local page = { id = "addons", icon = "blocks", sort = "name" }
ns.AddonsPage = page

local LIST_WIDTH, ROW = 412, 46
local list, search, order, sets, bottom, detail, scope
local needle = ""

local SORTS = { "name", "cost", "on", "off" }

local function chooseSort(id)
	page.sort = id
	order:Refresh()
	list:ScrollTo(0, true)
	page.Refresh()
end

local function costColor(ms)
	return ms > 1 and K.BAD or ms > 0.4 and K.WARN or K.GOOD
end
page.CostColor = costColor

local function buildRow(row)
	row.back = K.Surface(row, "row")
	row.back:SetVertexColor(1, 0.80, 0.40)
	row.back:SetAlpha(0)
	row.icon = row:CreateTexture(nil, "ARTWORK")
	row.icon:SetSize(28, 28)
	row.icon:SetPoint("LEFT", 10, 0)
	row.title = K.Text(row, "plain", nil, 196)
	row.sub = K.Text(row, "soft", nil, 196)
	row.sub:SetTextColor(unpack(K.FAINT))
	row.cost = K.Text(row, "soft")
	row.cost:SetPoint("RIGHT", -64, 6)
	row.bar = K.Bar(row, 74, 5)
	row.bar:SetPoint("RIGHT", -64, -10)
	row.switch = K.Switch(row, function() return row.item ~= nil and A.IsOn(row.item.name) end, function(on)
		page.chosen = row.item
		A.Set(row.item, on)
	end)
	row.switch:SetPoint("RIGHT", -10, 0)
	row:SetScript("OnEnter", function(self) if page.chosen ~= self.item then self.back:SetAlpha(0.08) end end)
	row:SetScript("OnLeave", function(self) if page.chosen ~= self.item then self.back:SetAlpha(0) end end)
	row:SetScript("OnClick", function(self)
		K.ClickSound()
		page.chosen = self.item
		page.Refresh()
		K.FadeIn(detail.body, 0.18)
	end)
end

local dearest = 0.01
local function bindRow(row, family)
	local on = A.IsOn(family.name)
	O.SetIcon(row.icon, family.name)
	row.icon:SetDesaturated(not on)
	row.title:SetText(ns.ShortTitle(family.title, 58))
	row.title:SetTextColor(unpack(on and K.WHITE or K.FAINT))
	local sub = A.Changed(family) and K.Tint(K.GOLD, on and L.TURNS_ON or L.TURNS_OFF) or #family.members > 1 and L.WITH_PARTS:format(ns.Count(#family.members - 1, "PARTS")) or nil
	row.sub:SetText(sub or "")
	row.title:ClearAllPoints()
	if sub and row.title:GetStringHeight() < 20 then
		row.title:SetPoint("TOPLEFT", 48, -8)
		row.sub:SetPoint("TOPLEFT", 48, -25)
	else
		row.sub:SetText("")
		row.title:SetPoint("LEFT", 48, 0)
	end
	local cost = (on or A.Changed(family)) and A.Cost(family) or 0
	local frame = A.FrameTime()
	row.cost:SetText(cost >= 0.005 and frame > 0 and ns.Number(cost / frame * 100, 1) .. "%" or "")
	row.bar:SetShown(cost >= 0.005)
	if cost >= 0.005 then row.bar:SetShare(cost / dearest, costColor(cost), row.family ~= family) end
	row.family = family
	row.back:SetAlpha(page.chosen == family and 0.18 or 0)
	row.switch:Refresh(true)
	row.switch:SetUsable(family.name ~= folder)
end

local function visible()
	local out = {}
	dearest = 0.01
	local cost = {}
	for _, family in ipairs(A.List()) do
		-- Keep toggled addons in the filtered list until the reload.
		local on, changed = A.IsOn(family.name), A.Changed(family)
		local fits = needle == "" or family.title:lower():find(needle, 1, true) or family.name:lower():find(needle, 1, true)
		if fits and (changed or not (page.sort == "on" and not on) and not (page.sort == "off" and on)) then
			out[#out + 1] = family
			cost[family] = (on or changed) and A.Cost(family) or 0
			dearest = math.max(dearest, cost[family])
		end
	end
	if page.sort == "cost" then
		table.sort(out, function(a, b)
			if cost[a] ~= cost[b] then return cost[a] > cost[b] end
			return a.title:lower() < b.title:lower()
		end)
	end
	return out
end

local function setItems()
	local items = { { text = L.SETS_HELP, title = true } }
	for _, set in ipairs(ns.db.sets) do
		items[#items + 1] = { text = set.name, note = L.SET_USE, func = function() A.Apply(set.on) end }
	end
	items[#items + 1] = { text = L.SET_SAVE, func = function()
		K.AskName(L.SET_SAVE, L.SET_SAVE_TEXT, function(name)
			A.SaveSet(name)
			page.Refresh()
		end)
	end }
	for _, set in ipairs(ns.db.sets) do
		items[#items + 1] = { text = L.SET_DELETE:format(set.name), danger = true, func = function() A.DeleteSet(set.name) end }
	end
	return items
end

function page.AskHunt()
	if ns.Hunt.State() then
		ns.Hunt.Show()
		return
	end
	local n = ns.Hunt.CountSuspects()
	if n < 2 then
		K.Toast("target", L.HUNT, L.HUNT_FEW, nil, nil, 5)
		return
	end
	K.Ask(L.HUNT, L.HUNT_TEXT:format(ns.Count(n, "ADDONS_"), ns.Hunt.StepsLeft(n)), L.HUNT_GO, function()
		if ns.Hunt.Start() then ReloadUI() end
	end)
end

local function buildDetail(parent)
	local width = W.PAGE_WIDTH - LIST_WIDTH - 14
	detail = K.Card(parent)
	detail:SetPoint("TOPLEFT", LIST_WIDTH + 14, -96)
	detail:SetPoint("BOTTOMRIGHT", 0, 46)
	local body = CreateFrame("Frame", nil, detail)
	body:SetAllPoints()
	detail.body = body
	body.icon = body:CreateTexture(nil, "ARTWORK")
	body.icon:SetSize(46, 46)
	body.icon:SetPoint("TOPLEFT", 16, -16)
	body.title = K.Text(body, "body", nil, width - 90)
	body.title:SetTextColor(unpack(K.GOLD))
	body.title:SetPoint("TOPLEFT", 72, -17)
	body.version = K.Text(body, "soft", nil, width - 90)
	body.version:SetPoint("TOPLEFT", body.title, "BOTTOMLEFT", 0, -3)
	body.text = K.Text(body, "plain", nil, width - 32)
	body.settings = K.Button(body, L.ITS_SETTINGS, function(self)
		if self.owner then O.OpenSettings(self.owner) else O.Open(page.chosen.name) end
	end)
	body.show = K.Button(body, L.SHOW_ON_SCREEN, function()
		if ns.Pointer.ShowAll(page.chosen, function() W.Return("show") end) == 0 then
			K.Toast("lens", page.chosen.title, L.NOTHING_ON_SCREEN, nil, nil, 5)
		else
			W.StepAside("show", page.chosen.title)
		end
	end)
	body.show:SetPoint("BOTTOMLEFT", 14, 14)
	body.settings:SetPoint("BOTTOMLEFT", 14, 50)
	detail.empty = K.Text(detail, "soft", L.CHOOSE_ADDON, width - 40)
	detail.empty:SetPoint("CENTER")
	detail.empty:SetJustifyH("CENTER")
end

local function refreshDetail()
	local family = page.chosen
	local body = detail.body
	body:SetShown(family ~= nil)
	detail.empty:SetShown(family == nil)
	if not family then return end
	O.SetIcon(body.icon, family.name)
	body.title:SetText(family.title)
	body.version:SetText(family.version ~= "" and L.VERSION:format(family.version) or "")
	local lines = {}
	if family.notes and family.notes ~= "" then lines[#lines + 1] = K.Tint(K.SOFT, family.notes) end
	local on, changed = A.IsOn(family.name), A.Changed(family)
	if changed then lines[#lines + 1] = K.Tint(K.GOLD, on and L.TURNS_ON or L.TURNS_OFF) end
	if on ~= changed then
		local cost, frame = A.Cost(family), A.FrameTime()
		if cost >= 0.005 and frame > 0 then
			lines[#lines + 1] = L.COSTS:format(K.Tint(costColor(cost), L.MS:format(ns.Number(cost, 2))), ns.Number(cost / frame * 100, 1))
			local gain = math.floor(1000 / math.max(frame - cost, 0.1) - 1000 / frame + 0.5)
			if gain >= 1 then lines[#lines] = lines[#lines] .. " " .. L.WITHOUT_IT:format(gain) end
		elseif A.CanMeasure() then
			lines[#lines + 1] = K.Tint(K.GOOD, L.COSTS_NOTHING)
		end
		local hitches = A.Hitches(family)
		if hitches > 0 then lines[#lines + 1] = K.Tint(K.WARN, L.HITCHES:format(ns.Count(hitches, "TIMES"))) end
	elseif not changed then
		lines[#lines + 1] = K.Tint(K.FAINT, L.IS_OFF)
	end
	local needed = A.NeededBy(family)
	if #needed > 0 then
		local more = #needed > 3 and L.AND_MORE:format(#needed - 3) or ""
		lines[#lines + 1] = K.Tint(K.WARN, L.NEEDED_BY:format(table.concat(needed, ", ", 1, math.min(#needed, 3)) .. more))
	end
	local seen = ns.Journal.List(nil, family.name)
	if #seen > 0 then
		lines[#lines + 1] = K.Tint(K.GOLD, L.SEEN_DOING) .. "\n" .. ns.JournalPage.Sentence(seen[1])
		for i = 2, math.min(#seen, 3) do lines[#lines + 1] = ns.JournalPage.Sentence(seen[i]) end
	end
	local y = math.max(74, body.title:GetStringHeight() + body.version:GetStringHeight() + 32)
	body.text:SetPoint("TOPLEFT", 16, -y)
	-- Drop trailing lines until it fits.
	repeat
		body.text:SetText(table.concat(lines, "\n\n"))
	until body.text:GetStringHeight() <= detail:GetHeight() - y - 92 or not table.remove(lines)
	body.settings.owner = nil
	for _, name in ipairs(family.members) do
		if not body.settings.owner and O.HasSettings(name) then body.settings.owner = name end
	end
	body.settings:SetLabel(body.settings.owner and L.ITS_SETTINGS or L.OPEN_ADDON)
	body.settings:SetShown(body.settings.owner ~= nil or family.name ~= folder and O.CanOpen(family.name))
end

function page.Build(parent)
	needle = ""
	search = K.Search(parent, 206, L.SEARCH, function(text)
		text = text:lower()
		if text == needle then return end
		needle = text
		list:ScrollTo(0, true)
		page.Refresh()
	end)
	search:SetPoint("TOPLEFT", 0, -56)
	order = K.Choice(parent, 196, function()
		local items = {}
		for _, id in ipairs(SORTS) do
			items[#items + 1] = { text = L["SORT_" .. id:upper()], checked = page.sort == id, func = function() chooseSort(id) end }
		end
		return items
	end)
	order:SetPoint("TOPLEFT", 216, -55)
	sets = K.Button(parent, L.SETS, function(self) K.Menu(self, setItems(), 250) end)
	sets:SetPoint("TOPLEFT", LIST_WIDTH + 14, -55)
	local hunt = K.Button(parent, L.HUNT, page.AskHunt)
	hunt:SetPoint("LEFT", sets, "RIGHT", 8, 0)
	hunt.tipTitle, hunt.tipText = L.HUNT, L.HUNT_TIP

	list = K.List(parent, ROW, buildRow, bindRow)
	list:SetPoint("TOPLEFT", 0, -96)
	list:SetPoint("BOTTOMLEFT", 0, 46)
	list:SetWidth(LIST_WIDTH)
	list.none = K.Text(parent, "soft", L.NOTHING_FOUND, LIST_WIDTH - 40)
	list.none:SetPoint("TOPLEFT", 14, -110)

	buildDetail(parent)

	scope = K.Choice(parent, 206, function()
		return {
			{ text = L.SCOPE_ONE, checked = not ns.db.allCharacters, func = function() A.SetScope(false) end },
			{ text = L.SCOPE_ALL, checked = ns.db.allCharacters, func = function() A.SetScope(true) end },
		}
	end)
	scope:SetPoint("BOTTOMLEFT", 0, 4)
	scope.tipTitle, scope.tipText = L.SCOPE, L.SCOPE_TIP

	bottom = CreateFrame("Frame", nil, parent)
	bottom:SetPoint("BOTTOMRIGHT", 0, 0)
	bottom:SetSize(W.PAGE_WIDTH - 216, 38)
	bottom.apply = K.Button(bottom, L.APPLY, ReloadUI, true)
	bottom.apply:SetPoint("RIGHT", 0, 0)
	bottom.undo = K.Button(bottom, L.UNDO, A.Undo)
	bottom.undo:SetPoint("RIGHT", bottom.apply, "LEFT", -8, 0)
	bottom.text = K.Text(bottom, "plain", nil, 150)
	bottom.text:SetPoint("RIGHT", bottom.undo, "LEFT", -12, 0)
	bottom.text:SetJustifyH("RIGHT")
	bottom:Hide()
end

function page.Refresh(live)
	local items = visible()
	if live and list:IsMouseOver() then list:Refresh() else list:SetItems(items) end
	list.none:SetShown(#list.items == 0)
	order:Refresh()
	scope:Refresh()
	refreshDetail()
	local changed = A.CountChanged()
	bottom.text:SetText(ns.Count(changed, "CHANGES"))
	if changed > 0 and not bottom:IsShown() then K.FadeIn(bottom, 0.2) elseif changed == 0 then bottom:Hide() end
end

function page.Reveal()
	needle = ""
	search:SetText("")
	page.sort = "name"
	page.Refresh()
	for i, family in ipairs(list.items) do
		if family == page.chosen then list:ScrollTo((i - 4) * ROW) end
	end
end

W.AddPage(page)
