local _, ns = ...
local K, L, C, O = ns.Kit, ns.L, ns.Collector, ns.Owner

-- Popup with favorites, collected minimap buttons and launchers for addons that have none.
local D = {}
ns.Drawer = D

local CELL, ICON, PAD, FOOT = 32, 29, 12, 38
local LEAST = 160
local NAMED = 176
local drawer
-- Item being dragged; current grid layout.
local lifted, grid
local cells = {}

local function cellAt(i)
	local cell = cells[i]
	if cell then return cell end
	cell = CreateFrame("Frame", nil, drawer)
	cell.back = K.Surface(cell, "row")
	cell.back:SetVertexColor(1, 0.80, 0.40, 0.07)
	cell.label = K.Text(cell, "plain", nil, NAMED - CELL - 8)
	cell.label:SetPoint("LEFT", CELL + 2, 0)
	cells[i] = cell
	return cell
end

-- Launcher for an addon without a minimap button.
local function launch(cell, family)
	local b = cell.launch
	if not b then
		b = CreateFrame("Button", nil, cell)
		b:SetSize(ICON, ICON)
		b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
		b:RegisterForDrag("LeftButton")
		b:SetScript("OnDragStart", function(self) D.Lift(self.family, self) end)
		b:SetScript("OnDragStop", function() D.Drop() end)
		b.icon = K.Icon(b, nil, ICON - 6)
		b.icon:SetPoint("CENTER")
		b.glow = b:CreateTexture(nil, "OVERLAY")
		b.glow:SetAllPoints(b.icon)
		b.glow:SetColorTexture(1, 0.85, 0.5, 0.22)
		b.glow:Hide()
		b:SetScript("OnEnter", function(self)
			if lifted then return end
			self.glow:Show()
			K.ShowTip(self, self.family.title, L.LAUNCH_TIP)
		end)
		b:SetScript("OnLeave", function(self)
			self.glow:Hide()
			K.HideTip(self)
		end)
		b:SetScript("OnClick", function(self, which)
			K.ClickSound()
			K.HideTip(self)
			local name = self.family.name
			if which == "RightButton" then
				D.Close()
				ns.Window.OpenAddon(name)
			elseif O.Open(name) then
				D.Close()
			else
				-- The client does not open its settings panel in combat.
				ns.Print(L.OPENS_LATER:format(self.family.title))
				ns.AfterCombat("launch", function() O.Open(name) end)
			end
		end)
		cell.launch = b
	end
	b.family = family
	b:SetFrameLevel(cell:GetFrameLevel() + 2)
	b:ClearAllPoints()
	b:SetPoint("CENTER", cell, "LEFT", (CELL - 2) / 2, 0)
	O.SetIcon(b.icon, family.name)
	b:Show()
end

-- Unseen count, unless our main button already shows it.
local function news()
	return (ns.MapButton.Holder() == ns.MapButton.frame or not ns.db.map.shown) and ns.Journal.unseen or 0
end

function D.Layout()
	if not drawer or not drawer:IsShown() or lifted then return end
	local list, rest = C.Menu()
	local favorites = #list
	for _, item in ipairs(rest) do list[#list + 1] = item end
	local named = ns.db.buttons.names
	local width = named and NAMED or CELL
	local columns = named and math.max(math.ceil(#list / 12), #list > 8 and 2 or 1) or math.min(math.max(math.ceil(math.sqrt(#list * 1.6)), 5), 10)
	local wide = math.max(columns * width, LEAST)
	-- Placeholder text while there are no favorites.
	drawer.hint:SetShown(favorites == 0 and #list > 0)
	drawer.hint:SetWidth(wide - 8)
	local above = favorites > 0 and math.ceil(favorites / columns) * CELL or #list > 0 and drawer.hint:GetStringHeight() + 10 or 0
	grid = { list = list, favorites = favorites, columns = columns, width = width, split = PAD + above + 4 }
	drawer.zone:SetSize(wide, math.max(above, 1))
	drawer.zone:SetShown(above > 0)
	drawer.line:SetShown(above > 0)
	drawer.line:SetPoint("TOPLEFT", PAD, -grid.split + 1)
	drawer.line:SetPoint("TOPRIGHT", -PAD, -grid.split + 1)
	local start = above > 0 and grid.split + 4 or PAD
	local staying = {}
	for _, entry in ipairs(list) do staying[entry] = true end
	C.Unplace(staying)
	for i, entry in ipairs(list) do
		local cell = cellAt(i)
		local n, top = i - 1, PAD
		if i > favorites then n, top = i - favorites - 1, start end
		cell:SetSize(width - 2, CELL - 2)
		cell:ClearAllPoints()
		cell:SetPoint("TOPLEFT", PAD + (n % columns) * width + 1, -top - math.floor(n / columns) * CELL - 1)
		cell.label:SetShown(named)
		cell.label:SetText(named and ns.ShortTitle(entry.title, 36) or "")
		if cell.launch then cell.launch:Hide() end
		if entry.frame then C.Place(entry, cell, ICON, (CELL - 2) / 2) else launch(cell, entry) end
		cell:Show()
	end
	for i = #list + 1, #cells do cells[i]:Hide() end
	drawer.empty:SetShown(#list == 0)
	local rows = math.max(math.ceil(#rest / columns), #list == 0 and 1 or 0)
	local told = news()
	drawer.told = told
	drawer.news:SetShown(told > 0)
	drawer.news:SetLabel(L.NEWS:format(told))
	drawer:SetSize(wide + PAD * 2, start + rows * CELL + FOOT + 4 + (told > 0 and 38 or 0))
	drawer.shownCount = #list
end

-- Returns "favorites" and the insert index, "rest", or nil outside of the menu.
local function target()
	local scale = drawer:GetEffectiveScale()
	local x, y = GetCursorPosition()
	x, y = x / scale - drawer:GetLeft(), drawer:GetTop() - y / scale
	if x < -CELL or y < -CELL or x > drawer:GetWidth() + CELL or y > drawer:GetHeight() + CELL then return nil end
	if y >= grid.split then return "rest" end
	local column = math.min(math.max(math.floor((x - PAD) / grid.width + 0.5), 0), grid.columns)
	local row = math.min(math.max(math.floor((y - PAD) / CELL), 0), math.max(math.ceil(grid.favorites / grid.columns) - 1, 0))
	local at = math.min(row * grid.columns + column, grid.favorites)
	return "favorites", at
end

local function carry()
	C.Carry(lifted.frame, GetCursorPosition())
	local zone, at = target()
	drawer.zone:SetAlpha(zone == "favorites" and 0.30 or 0.14)
	drawer.marker:SetShown(zone == "favorites" and grid.favorites > 0)
	if zone == "favorites" then
		local row = math.floor(at / grid.columns)
		drawer.marker:SetPoint("TOP", drawer, "TOPLEFT", PAD + (at - row * grid.columns) * grid.width, -PAD - row * CELL)
	end
end

function D.Lift(item, frame)
	if not D.IsOpen() then return end
	K.HideTip(frame)
	GameTooltip:Hide()
	lifted = { item = item, frame = frame }
	frame:SetFrameLevel(drawer:GetFrameLevel() + 40)
	carry()
end

function D.Drop()
	if not lifted then return end
	local item, frame = lifted.item, lifted.frame
	local zone, at = target()
	lifted = nil
	drawer.marker:Hide()
	drawer.zone:SetAlpha(0)
	-- LibDBIcon keeps the pressed texture coords until OnMouseUp.
	if frame.isMouseDown and frame.icon and frame.icon.UpdateCoord then
		frame.isMouseDown = false
		frame.icon:UpdateCoord()
	end
	if zone then C.SetFavorite(item, zone == "favorites", at and at < grid.favorites and grid.list[at + 1] or nil) end
	D.Layout()
end

-- Grows away from the nearest screen edge.
local function anchor()
	local button = ns.MapButton.Holder()
	drawer:ClearAllPoints()
	if not button or not button:IsVisible() then
		drawer:SetPoint("CENTER")
		return 0
	end
	local scale = button:GetEffectiveScale() / UIParent:GetEffectiveScale()
	local x, y = button:GetCenter()
	local below = y * scale > UIParent:GetHeight() / 2
	local left = x * scale > UIParent:GetWidth() / 2
	local v, h = below and "TOP" or "BOTTOM", left and "RIGHT" or "LEFT"
	drawer:SetPoint(v .. h, button, (below and "BOTTOM" or "TOP") .. h, 0, below and -6 or 6)
	return below and 1 or -1
end

local function mouseInside()
	if drawer:IsMouseOver(8, -8, -8, 8) then return true end
	local button = ns.MapButton.Holder()
	return button and button:IsVisible() and button:IsMouseOver()
end

-- A context menu anchored to one of the buttons must not lose its anchor.
local function menuOpen()
	if K.MenuOpen() then return true end
	local manager = Menu and Menu.GetManager and ns.Call(Menu.GetManager)
	return manager and ns.Read(manager, "IsAnyMenuOpen") == true
end

local away = 0
local function watch(_, elapsed)
	if lifted then carry() return end
	if D.pinned then return end
	away = (mouseInside() or menuOpen()) and 0 or away + elapsed
	if away > 0.6 then D.Close() end
end

local function build()
	drawer = CreateFrame("Frame", "OverseerDrawer", UIParent)
	drawer:SetFrameStrata("DIALOG")
	drawer:SetClampedToScreen(true)
	drawer:EnableMouse(true)
	drawer:Hide()
	K.Surface(drawer, "tip")
	drawer.empty = K.Text(drawer, "soft", L.DRAWER_EMPTY, LEAST - 8)
	drawer.empty:SetPoint("TOPLEFT", PAD + 4, -PAD - 6)
	drawer.zone = CreateFrame("Frame", nil, drawer)
	K.Surface(drawer.zone, "row"):SetVertexColor(1, 0.80, 0.40)
	drawer.zone:SetAlpha(0)
	drawer.zone:SetPoint("TOPLEFT", PAD, -PAD)
	drawer.hint = K.Text(drawer, "soft", L.FAVORITES_HINT, LEAST - 8)
	drawer.hint:SetPoint("TOPLEFT", PAD + 4, -PAD - 5)
	drawer.line = K.Line(drawer, 0.4)
	drawer.marker = CreateFrame("Frame", nil, drawer)
	drawer.marker:SetSize(3, CELL)
	drawer.marker:SetFrameLevel(drawer:GetFrameLevel() + 30)
	drawer.marker:Hide()
	K.Surface(drawer.marker, "row"):SetVertexColor(1, 0.80, 0.40)
	drawer.news = K.Button(drawer, "", function()
		D.Close()
		ns.JournalPage.ShowNews()
	end, true)
	drawer.news:SetPoint("BOTTOM", 0, FOOT + 6)
	local line = K.Line(drawer, 0.4)
	line:SetPoint("BOTTOMLEFT", 10, FOOT)
	line:SetPoint("BOTTOMRIGHT", -10, FOOT)
	local x = 10
	for _, item in ipairs({
		{ "aim", L.BIND_POINT, function() D.Close() ns.Pointer.Start() end },
		{ "eye", L.BIND_WINDOW, function() D.Close() ns.Window.Open() end },
	}) do
		local b = K.SignButton(drawer, item[1], item[2], item[3])
		b:SetPoint("BOTTOMLEFT", x, 6)
		x = x + 32
	end
	local names = K.SignButton(drawer, "dots", L.DRAWER_NAMES, function()
		ns.db.buttons.names = not ns.db.buttons.names
		D.Layout()
	end)
	names.sign:Hide()
	names.letters = K.Text(names, "body", "Aa")
	names.letters:SetTextColor(unpack(K.SOFT))
	names.letters:SetPoint("CENTER")
	names:SetPoint("BOTTOMLEFT", x, 6)
	drawer.close = K.CloseButton(drawer, function() D.Close() end, L.CLOSE)
	drawer.close:SetPoint("BOTTOMRIGHT", -12, 9)
	drawer:SetScript("OnUpdate", watch)
	drawer:SetScript("OnHide", function()
		D.pinned, lifted = false, nil
		drawer.marker:Hide()
		drawer.zone:SetAlpha(0)
	end)
	K.CloseOnEscape("OverseerDrawer", drawer)
end

function D.IsOpen()
	return drawer ~= nil and drawer:IsShown() and not D.closing
end

function D.Open(pinned)
	if not drawer then build() end
	D.pinned = pinned or D.pinned
	if D.IsOpen() then return end
	-- Catch buttons created since the last scan.
	if C.Scan() then C.Apply() end
	D.closing = false
	away = 0
	drawer:SetAlpha(0)
	drawer:Show()
	D.Layout()
	local direction = anchor()
	local point, relative, to, x, y = drawer:GetPoint(1)
	K.Animate(drawer, "fade", 0.20, function(t)
		drawer:SetAlpha(t)
		if relative then drawer:SetPoint(point, relative, to, x, y + 10 * direction * (1 - t)) end
	end)
	-- Only alpha: scaling a cell also scales its offset and makes the icon fly in from the corner.
	for i = 1, drawer.shownCount do K.FadeIn(cells[i], 0.16, math.min(i * 0.01, 0.16)) end
end

function D.Close()
	if not D.IsOpen() then return end
	D.closing = true
	D.pinned = false
	K.FadeOut(drawer, 0.12)
end

function D.Toggle()
	if D.IsOpen() and D.pinned then D.Close() else D.Open(true) end
end

-- Return the buttons before the frame is replaced.
function D.Reset()
	if not drawer then return end
	drawer:Hide()
	C.Unplace()
	drawer = nil
	wipe(cells)
end

function Overseer_ToggleDrawer()
	if C.IsOn() then D.Toggle() else ns.Window.Open("minimap") end
end

ns.Listen("BUTTONS", D.Layout)
ns.Listen("JOURNAL", function()
	if D.IsOpen() and drawer.told ~= news() then D.Layout() end
end)
