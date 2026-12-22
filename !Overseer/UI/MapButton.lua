local _, ns = ...
local K, L = ns.Kit, ns.L

-- Minimap buttons: one for the window, one for the addon menu. Both can be dragged along the minimap edge or
-- anywhere on the screen.
local B = {}
ns.MapButton = B

local SIZE = 34
local eye, bag

-- GetMinimapShape() -> quadrants with square corners.
local SQUARE = {
	SQUARE = { true, true, true, true },
	["CORNER-TOPLEFT"] = { false, true, false, false }, ["CORNER-TOPRIGHT"] = { true, false, false, false },
	["CORNER-BOTTOMLEFT"] = { false, false, true, false }, ["CORNER-BOTTOMRIGHT"] = { false, false, false, true },
	["SIDE-LEFT"] = { false, true, true, false }, ["SIDE-RIGHT"] = { true, false, false, true },
	["SIDE-TOP"] = { true, true, false, false }, ["SIDE-BOTTOM"] = { false, false, true, true },
	["TRICORNER-TOPLEFT"] = { true, true, true, false }, ["TRICORNER-TOPRIGHT"] = { true, true, false, true },
	["TRICORNER-BOTTOMLEFT"] = { false, true, true, true }, ["TRICORNER-BOTTOMRIGHT"] = { true, false, true, true },
}

-- Until it is moved, the second button follows the first.
local function spotOf(button)
	local db = button.db
	if db.x or db.angle then return db.x, db.y, db.angle end
	local lead = ns.db.map
	if lead.x then
		local step = SIZE * 1.15
		return lead.x + (lead.x + step > UIParent:GetWidth() - SIZE / 2 and -step or step), lead.y
	end
	return nil, nil, lead.angle + math.deg(SIZE * 1.15 / (Minimap:GetWidth() / 2 + 6))
end

local function place(button)
	local x, y, angle = spotOf(button)
	button:ClearAllPoints()
	button:SetClampedToScreen(x ~= nil)
	if x then
		button:SetPoint("CENTER", UIParent, "BOTTOMLEFT", x, y)
		return
	end
	angle = math.rad(angle)
	x, y = math.cos(angle), math.sin(angle)
	local quarter = x >= 0 and (y >= 0 and 1 or 4) or (y >= 0 and 2 or 3)
	local shape = SQUARE[ns.Call(GetMinimapShape) or "ROUND"]
	local rx, ry = Minimap:GetWidth() / 2 + 6, Minimap:GetHeight() / 2 + 6
	if shape and shape[quarter] then
		local reach = 1 / math.max(math.abs(x), math.abs(y))
		x, y = x * reach, y * reach
	end
	-- Parented to UIParent while dragging, so the scales can differ.
	local scale = Minimap:GetEffectiveScale() / button:GetEffectiveScale()
	button:SetPoint("CENTER", Minimap, "CENTER", x * rx * scale, y * ry * scale)
end

function B.Place()
	for _, button in pairs({ eye, bag }) do
		if not button.dragged then
			button:SetParent(spotOf(button) and UIParent or Minimap)
			button:SetFrameStrata("MEDIUM")
			button:SetFrameLevel(20)
			place(button)
		end
	end
end

local function drag(button)
	local scale = UIParent:GetEffectiveScale()
	local cx, cy = GetCursorPosition()
	local mx, my = Minimap:GetCenter()
	local mscale = Minimap:GetEffectiveScale()
	local dx, dy = cx / mscale - mx, cy / mscale - my
	local db = button.db
	-- Snaps to the minimap edge when close to it.
	if math.sqrt(dx * dx + dy * dy) < Minimap:GetWidth() * 0.95 then
		db.x, db.y = nil, nil
		db.angle = math.deg(math.atan2(dy, dx)) % 360
	else
		db.x, db.y, db.angle = cx / scale, cy / scale, button == eye and db.angle or nil
	end
	place(button)
end

local function menu()
	local G = ns.Graphics
	return {
		{ text = "Overseer", title = true },
		{ text = L.BIND_POINT, func = ns.Pointer.Start },
		{ text = L.BIND_WINDOW, func = function() ns.Window.Open() end },
		{ text = L.METER, checked = ns.db.meter.on, func = Overseer_ToggleMeter },
		{ text = L.TEST_PLACE, disabled = G.trial ~= nil or ns.InCombat(), func = ns.GraphicsPage.Test },
	}
end

local function make(name, art, glow, db)
	local button = CreateFrame("Button", name, Minimap)
	button.db = db
	button:SetSize(SIZE, SIZE)
	button:RegisterForClicks("LeftButtonUp", "RightButtonUp")
	button:RegisterForDrag("LeftButton")
	button.halo = button:CreateTexture(nil, "BACKGROUND")
	button.halo:SetSize(SIZE * 1.9, SIZE * 1.9)
	button.halo:SetPoint("CENTER")
	K.Art(button.halo, "glow")
	button.halo:SetVertexColor(unpack(glow))
	button.halo:SetBlendMode("ADD")
	button.halo:SetAlpha(0)
	button.icon = button:CreateTexture(nil, "ARTWORK")
	button.icon:SetSize(SIZE, SIZE)
	K.Art(button.icon, art)
	button.icon:SetPoint("CENTER")
	button.at_hot = 0
	local function heat(v)
		button.halo:SetAlpha(v * 0.8)
		button.icon:SetSize(SIZE * (1 + 0.12 * v), SIZE * (1 + 0.12 * v))
	end
	button:SetScript("OnEnter", function(self)
		K.Glide(self, "hot", 1, 0.18, heat, { ease = K.easeBack })
		if ns.Pointer.active then return end
		if self == B.Holder() and ns.db.buttons.hover then
			C_Timer.After(0.15, function()
				if self:IsMouseOver() and self:IsVisible() and not self.dragged and not ns.Pointer.active then ns.Drawer.Open() end
			end)
		elseif self == bag then
			K.ShowTip(self, L.BAG_BUTTON, L.BAG_HELP)
		else
			K.ShowTip(self, "Overseer", self == B.Holder() and L.BUTTON_HELP_DRAWER or L.BUTTON_HELP)
		end
	end)
	button:SetScript("OnLeave", function(self)
		K.Glide(self, "hot", 0, 0.25, heat)
		K.HideTip(self)
	end)
	button:SetScript("OnClick", function(self, which)
		K.HideTip(self)
		if which == "RightButton" then
			ns.Drawer.Close()
			if self == bag then ns.Window.Open("minimap") else K.Menu(self, menu()) end
		elseif self == B.Holder() then
			ns.Drawer.Toggle()
		elseif ns.Journal.unseen > 0 then
			ns.JournalPage.ShowNews()
		else
			ns.Window.Toggle()
		end
	end)
	button:SetScript("OnDragStart", function(self)
		K.HideTip(self)
		ns.Drawer.Close()
		self.dragged = true
		self:SetParent(UIParent)
		self:SetScript("OnUpdate", drag)
	end)
	button:SetScript("OnDragStop", function(self)
		self.dragged = nil
		self:SetScript("OnUpdate", nil)
		B.Place()
	end)
	return button
end

-- The button that opens the menu: the second one, or the main one if that is hidden.
function B.Holder()
	if not ns.Collector.IsOn() then return nil end
	if bag and bag:IsShown() then return bag end
	return eye and eye:IsShown() and eye or nil
end

function B.Badge()
	if not eye then return end
	local n = ns.Journal.unseen
	local was = eye.badge:IsShown()
	eye.badge:SetShown(n > 0)
	eye.badge.text:SetText(n > 9 and "9+" or n)
	if n > 0 and not was then
		K.Animate(eye.badge, "pop", 0.3, function(t) eye.badge:SetScale(math.max(t, 0.05)) end, { ease = K.easeBack })
	end
end

function B.Update()
	if ns.db.map.shown and not eye then
		eye = make("OverseerMapButton", "round_eye", { 0.75, 0.45, 1 }, ns.db.map)
		B.frame = eye
		eye.badge = CreateFrame("Frame", nil, eye)
		eye.badge:SetSize(17, 17)
		eye.badge:SetPoint("TOPRIGHT", 5, 4)
		K.Surface(eye.badge, "badge")
		eye.badge.text = K.Text(eye.badge, "plain")
		eye.badge.text:SetPoint("CENTER", 0, 0)
		eye.badge:Hide()
	end
	local gathers = ns.db.bag.shown and ns.db.buttons.gather
	if gathers and not bag then bag = make("OverseerAddonsButton", "round_blocks", { 1, 0.75, 0.35 }, ns.db.bag) end
	if eye then eye:SetShown(ns.db.map.shown) end
	if bag then bag:SetShown(gathers) end
	B.Place()
	B.Badge()
end

function B.Show(on)
	ns.db.map.shown = on
	B.Update()
	ns.Collector.Apply()
end

function B.ShowBag(on)
	ns.db.bag.shown = on
	if on then ns.db.buttons.gather = true end
	ns.Drawer.Close()
	B.Update()
	ns.Collector.Apply()
end

function Overseer_OnCompartmentClick(_, which)
	if which == "RightButton" then ns.Pointer.Start() else ns.Window.Toggle() end
end

ns.Listen("JOURNAL", function() ns.AfterCombat("badge", B.Badge) end)
ns.Listen("SEEN", B.Badge)
