local _, ns = ...
local K, L, O, C = ns.Kit, ns.L, ns.Owner, ns.Collector
local W = ns.Window

-- Where each addon button goes: menu, minimap or hidden.
local page = { id = "minimap", icon = "compass" }

local STATES = { "drawer", "front", "map", "hidden" }
local switches, list, notice, empty

-- The button's own icon, or the addon icon if there is none.
local function setIcon(texture, entry)
	local art = entry.frame.icon or entry.frame.Icon or entry.frame.texture
	local file = type(art) == "table" and ns.Read(art, "GetTexture")
	if file then
		texture:SetTexture(file)
		texture:SetTexCoord(0.08, 0.92, 0.08, 0.92)
	else
		texture:SetTexCoord(0, 1, 0, 1)
		O.SetIcon(texture, entry.owner)
	end
end

local function buildRow(row)
	row.back = K.Surface(row, "row")
	row.back:SetVertexColor(1, 0.80, 0.40, 0.05)
	row.icon = row:CreateTexture(nil, "ARTWORK")
	row.icon:SetSize(28, 28)
	row.icon:SetPoint("LEFT", 12, 0)
	row.title = K.Text(row, "plain", nil, 380)
	row.title:SetPoint("LEFT", 52, 0)
	row.choice = K.Choice(row, 206, function()
		local items = {}
		-- Rows are recycled; keep the item.
		local item = row.item
		if not item then return items end
		for _, state in ipairs(STATES) do
			items[#items + 1] = { text = L["STATE_" .. state], checked = C.State(item) == state, func = function() C.SetState(item, state) end }
		end
		return items
	end)
	row.choice:SetPoint("RIGHT", -8, 0)
end

local function bindRow(row, entry)
	setIcon(row.icon, entry)
	row.title:SetText(ns.ShortTitle(entry.title, 60) .. (entry.lost and "\n" .. K.Tint(K.WARN, L.BUTTON_LOST) or ""))
	row.choice:Refresh()
	row.choice:SetUsable(C.IsOn())
end

function page.Build(parent)
	local db = ns.db.buttons
	local card = K.Card(parent)
	card:SetSize(W.PAGE_WIDTH, 152)
	card:SetPoint("TOPLEFT", 0, -56)
	K.Icon(card, "compass", 72):SetPoint("LEFT", 18, 0)
	local width = W.PAGE_WIDTH - 140
	switches = {
		K.SwitchLine(card, L.COLLECT, C.IsOn, C.SetOn, width),
		K.SwitchLine(card, L.COLLECT_HOVER, function() return db.hover end, function(on) db.hover = on end, width),
		K.SwitchLine(card, L.DRAWER_NAMES, function() return db.names end, function(on)
			db.names = on
			ns.Drawer.Layout()
		end, width),
		K.SwitchLine(card, L.COLLECT_OTHERS, function() return db.others end, function(on)
			db.others = on
			ns.Drawer.Layout()
		end, width),
	}
	for i, line in ipairs(switches) do line:SetPoint("TOPLEFT", 114, -14 - (i - 1) * 32) end

	notice = K.Text(parent, "soft", nil, W.PAGE_WIDTH - 8)
	notice:SetPoint("TOPLEFT", 4, -222)
	list = K.List(parent, 48, buildRow, bindRow)
	list:SetPoint("TOPLEFT", 0, -262)
	list:SetPoint("BOTTOMRIGHT", 0, 8)
	empty = K.Text(parent, "soft", L.NO_BUTTONS, 400)
	empty:SetPoint("TOP", 0, -360)
	empty:SetJustifyH("CENTER")
end

function page.Refresh(live)
	-- Catch buttons created since the last scan.
	if not live and C.Scan() then C.Apply() end
	for _, line in ipairs(switches) do line.switch:Refresh() end
	if live and list:IsMouseOver() and #list.items > 0 then list:Refresh() else list:SetItems(C.list) end
	empty:SetShown(#C.list == 0)
	if C.taken then
		notice:SetText(K.Tint(K.WARN, L.TAKEN_NOTE:format(O.Title(C.taken))))
	else
		notice:SetText(C.IsOn() and L.MAP_NOTE_ON or L.MAP_NOTE_OFF)
	end
end

W.AddPage(page)
