local _, ns = ...
local K, L = ns.Kit, ns.L

-- Main window. Pages are built on first use; only the visible one is refreshed.
local W = { pages = {} }
ns.Window = W

local WIDTH, HEIGHT, NAV, TOP = 940, 664, 204, 66
W.PAGE_WIDTH = WIDTH - NAV - 40
W.PAGE_HEIGHT = HEIGHT - 46
local NAV_ROW, NAV_TOP = 56, 78
local frame, dock, aside

function W.AddPage(page)
	W.pages[#W.pages + 1] = page
end

function W.IsOpen(id)
	return frame ~= nil and frame:IsShown() and not frame.closing and (not id or W.current == id)
end

-- live: periodic refresh. Lists must not be reordered under the cursor then.
local function refresh()
	if not W.IsOpen() then return end
	for _, page in ipairs(W.pages) do
		if page.id == W.current and page.frame then page.Refresh(true) end
	end
end

-- Next frame for a single change, throttled to OFTEN for bursts.
local OFTEN = 0.25
local queued, drawnAt = false, 0
function W.Refresh()
	if queued or not W.IsOpen() then return end
	queued = true
	C_Timer.After(math.max(drawnAt + OFTEN - GetTime(), 0), function()
		queued, drawnAt = false, GetTime()
		refresh()
	end)
end

local function navButton(i, page)
	local b = CreateFrame("Button", nil, frame)
	b:SetSize(NAV - 20, NAV_ROW - 6)
	b:SetPoint("TOPLEFT", 14, -NAV_TOP - (i - 1) * NAV_ROW)
	b:SetFrameLevel(frame.pill:GetFrameLevel() + 2)
	b.icon = K.Icon(b, page.icon, 34)
	b.icon:SetPoint("CENTER", b, "LEFT", 28, 0)
	b.text = K.Text(b, "body", L["PAGE_" .. page.id:upper()], NAV - 80)
	b.text:SetPoint("LEFT", 54, 0)
	b.at_hot = 0
	local function heat(v)
		b.icon:SetSize(34 + 3 * v, 34 + 3 * v)
	end
	b:SetScript("OnEnter", function(self) K.Glide(self, "hot", 1, 0.16, heat, { ease = K.easeBack }) end)
	b:SetScript("OnLeave", function(self) K.Glide(self, "hot", 0, 0.22, heat) end)
	b:SetScript("OnClick", function()
		K.ClickSound()
		W.Go(page.id)
	end)
	page.button = b
end

function W.CopyLink()
	K.Copy(L.UPDATE_TITLE, ns.Version.link)
end

function W.ShowUpdate()
	if not frame then return end
	local version = ns.Version.Newer()
	frame.update:SetShown(version ~= nil)
	if not version then return end
	frame.update:SetLabel(L.UPDATE_BUTTON:format(version))
	frame.update.tipTitle, frame.update.tipText = L.UPDATE_TITLE, L.UPDATE_TEXT:format(version, ns.Version.mine)
end
ns.Listen("VERSION", W.ShowUpdate)

local function build()
	frame = CreateFrame("Frame", "OverseerWindow", UIParent)
	frame:SetSize(WIDTH, HEIGHT)
	frame:SetFrameStrata("HIGH")
	frame:SetToplevel(true)
	frame:SetClampedToScreen(true)
	frame:EnableMouse(true)
	frame:SetMovable(true)
	frame:Hide()
	K.Surface(frame, "window")
	local side = frame:CreateTexture(nil, "BORDER")
	side:SetPoint("TOPLEFT", 9, -9)
	side:SetPoint("BOTTOMLEFT", 9, 9)
	side:SetWidth(NAV - 4)
	side:SetColorTexture(0, 0, 0, 0.22)
	local seam = frame:CreateTexture(nil, "BORDER", nil, 1)
	seam:SetPoint("TOPLEFT", side, "TOPRIGHT")
	seam:SetPoint("BOTTOMLEFT", side, "BOTTOMRIGHT")
	seam:SetWidth(1)
	seam:SetColorTexture(0.45, 0.33, 0.17)

	local handle = CreateFrame("Frame", nil, frame)
	handle:SetPoint("TOPLEFT")
	handle:SetPoint("TOPRIGHT", -50, 0)
	handle:SetHeight(TOP - 8)
	handle:EnableMouse(true)
	handle:RegisterForDrag("LeftButton")
	handle:SetScript("OnDragStart", function() frame:StartMoving() end)
	handle:SetScript("OnDragStop", function()
		frame:StopMovingOrSizing()
		local x, y = frame:GetCenter()
		ns.db.window.x, ns.db.window.y = x * frame:GetScale(), y * frame:GetScale()
	end)

	local icon = K.Icon(frame, "eye", 36)
	icon:SetPoint("TOPLEFT", 28, -22)
	local name = K.Text(frame, "title", "Overseer")
	name:SetPoint("LEFT", icon, "RIGHT", 10, 0)

	frame.pill = CreateFrame("Frame", nil, frame)
	frame.pill:SetSize(NAV, NAV_ROW - 6)
	K.Surface(frame.pill, "nav")
	for i, page in ipairs(W.pages) do navButton(i, page) end

	frame.update = K.Button(frame, "", W.CopyLink)
	frame.update:SetPoint("BOTTOMLEFT", 20, 22)
	W.ShowUpdate()

	local close = K.CloseButton(frame, W.Close)
	close:SetPoint("TOPRIGHT", -20, -20)

	frame:SetScript("OnShow", function(self)
		self.ticker = self.ticker or C_Timer.NewTicker(1, refresh)
	end)
	frame:SetScript("OnHide", function(self)
		if self.ticker then self.ticker:Cancel() end
		self.ticker, self.closing = nil, nil
		K.HideTip()
		K.CloseMenu()
	end)
	K.CloseOnEscape("OverseerWindow", frame)
end

local function openPage(page, quiet)
	if not page.frame then
		page.frame = CreateFrame("Frame", nil, frame)
		page.frame:SetSize(W.PAGE_WIDTH, W.PAGE_HEIGHT)
		page.frame:SetPoint("TOPLEFT", NAV + 20, -TOP + 44)
		local title = K.Text(page.frame, "title", L["PAGE_" .. page.id:upper()])
		title:SetPoint("TOPLEFT", 0, 0)
		local note = K.Text(page.frame, "soft", L["NOTE_" .. page.id:upper()], W.PAGE_WIDTH - 40)
		note:SetPoint("TOPLEFT", 0, -26)
		page.Build(page.frame)
	end
	page.Refresh()
	page.frame:Show()
	if quiet then
		page.frame:SetAlpha(1)
		return
	end
	K.Animate(page.frame, "fade", 0.24, function(t)
		page.frame:SetAlpha(t)
		page.frame:SetPoint("TOPLEFT", NAV + 20 + 18 * (1 - t), -TOP + 44)
	end)
end

function W.Go(id)
	if W.current == id and W.IsOpen() then return end
	W.current = id
	for i, page in ipairs(W.pages) do
		local chosen = page.id == id
		page.button.text:SetTextColor(unpack(chosen and K.WHITE or K.SOFT))
		if chosen then
			K.Glide(frame, "pill", -NAV_TOP - (i - 1) * NAV_ROW, 0.30, function(y) frame.pill:SetPoint("TOPLEFT", 14, y) end, { ease = K.easeBack })
			openPage(page)
		elseif page.frame then
			page.frame:Hide()
		end
	end
end

function W.Open(id)
	if not frame then build() end
	W.Dismiss()
	ns.Pointer.Stop()
	id = id or W.current or "overview"
	if W.IsOpen() then
		W.Go(id)
		return
	end
	frame.closing = nil
	W.Layout()
	frame:Show()
	W.current = nil
	W.Go(id)
	K.Animate(frame, "fade", 0.20, function(t) frame:SetAlpha(t) end)
end

function W.Close()
	if not W.IsOpen() then return end
	frame.closing = true
	K.FadeOut(frame, 0.14)
end

-- Clamped to the screen size.
function W.Layout()
	if not frame then return end
	local db = ns.db.window
	local scale = math.min(db.scale, (UIParent:GetHeight() - 40) / HEIGHT, (UIParent:GetWidth() - 40) / WIDTH)
	frame:SetScale(scale)
	frame:ClearAllPoints()
	if db.x then
		frame:SetPoint("CENTER", UIParent, "BOTTOMLEFT", db.x / scale, db.y / scale)
	else
		frame:SetPoint("CENTER", 0, 10)
	end
end

----------------------------------------------------------------------------------------------------
-- While picking a frame or testing a place the window folds into a small dock below the minimap and reopens
-- afterwards.
----------------------------------------------------------------------------------------------------

local DOCK = 250

local function buildDock()
	dock = CreateFrame("Button", nil, UIParent)
	W.dock = dock
	-- Below the addon menu, which opens in the same spot.
	dock:SetFrameStrata("HIGH")
	dock:SetClampedToScreen(true)
	dock:Hide()
	K.Surface(dock, "tip")
	local body = CreateFrame("Frame", nil, dock)
	body:SetSize(DOCK, 10)
	body:SetPoint("CENTER")
	dock.body = body
	K.Icon(body, "eye", 30):SetPoint("LEFT", 14, 0)
	dock.text = K.Text(body, "name", nil, DOCK - 68)
	dock.text:SetPoint("TOPLEFT", 56, -12)
	dock.note = K.Text(body, "soft", L.DOCK_BACK, DOCK - 68)
	dock.note:SetPoint("TOPLEFT", dock.text, "BOTTOMLEFT", 0, -3)
	dock.bar = K.Bar(body, DOCK - 68, 5)
	dock.bar:SetPoint("TOPLEFT", dock.note, "BOTTOMLEFT", 0, -8)
	dock:SetScript("OnEnter", function() dock.note:SetTextColor(unpack(K.WHITE)) end)
	dock:SetScript("OnLeave", function() dock.note:SetTextColor(unpack(K.SOFT)) end)
	dock:SetScript("OnClick", function()
		K.ClickSound()
		W.Open()
	end)
end

-- Below the minimap, above it if the minimap is at the bottom, top right without one.
local function dockSpot(height)
	local wide, high = UIParent:GetWidth(), UIParent:GetHeight()
	local free = ns.db.map.x and ns.MapButton.frame
	local anchor = free and free:IsVisible() and free or Minimap
	local x, y = anchor:GetCenter()
	if not x or not anchor:IsVisible() then return wide - DOCK / 2 - 16, high - height / 2 - 16 end
	local scale = anchor:GetEffectiveScale() / UIParent:GetEffectiveScale()
	x, y = x * scale, y * scale
	local reach = anchor:GetHeight() / 2 * scale + height / 2 + 24
	return math.min(math.max(x, DOCK / 2 + 8), wide - DOCK / 2 - 8), y > high / 2 and y - reach or y + reach
end

local function putAway()
	aside = nil
	if not dock then return end
	if dock.ticker then dock.ticker:Cancel() end
	dock.ticker = nil
	K.FadeOut(dock, 0.12)
end

-- With "seconds" it shows progress and appears even if the window was closed.
function W.StepAside(owner, text, seconds)
	local open = W.IsOpen()
	if not open and not aside and not seconds then return end
	if not dock then buildDock() end
	aside = { owner = owner, open = open or aside ~= nil and aside.open }
	dock.text:SetText(text)
	dock.bar:SetShown(seconds ~= nil)
	if dock.ticker then dock.ticker:Cancel() end
	dock.ticker = nil
	if seconds then
		local started = GetTime()
		dock.bar.at_share = 0
		dock.bar:SetShare(0)
		dock.ticker = C_Timer.NewTicker(1, function() dock.bar:SetShare((GetTime() - started) / seconds) end)
	end
	local height = math.max(dock.text:GetStringHeight() + dock.note:GetStringHeight() + (seconds and 13 or 0) + 27, 54)
	dock.body:SetHeight(height)
	local x, y = dockSpot(height)
	local fromX, fromY, fromWidth, fromHeight = x, y, DOCK, height
	if open then
		local scale = frame:GetScale()
		fromX, fromY = frame:GetCenter()
		fromX, fromY, fromWidth, fromHeight = fromX * scale, fromY * scale, WIDTH * scale, HEIGHT * scale
		frame:Hide()
	end
	dock:Show()
	K.Animate(dock, "fade", 0.30, function(t)
		local rest = 1 - t
		dock:SetAlpha(1)
		dock:SetSize(DOCK + (fromWidth - DOCK) * rest, height + (fromHeight - height) * rest)
		dock:ClearAllPoints()
		dock:SetPoint("CENTER", UIParent, "BOTTOMLEFT", x + (fromX - x) * rest, y + (fromY - y) * rest)
		dock.body:SetAlpha(math.max(t * 2 - 1, 0))
	end)
end

-- Reopens the window if it was open. Returns whether it does. Deferred by a frame: Escape closes all special
-- frames at once.
function W.Return(owner)
	if not aside or aside.owner ~= owner then return false end
	local open = aside.open and not ns.MustHide()
	putAway()
	if open then
		C_Timer.After(0, function()
			-- A Blizzard panel is open; do not cover it.
			if ns.MustHide() or ns.Pointer.active or ns.Call(GetUIPanel, "center") then return end
			W.Open()
		end)
	end
	return open
end

-- Hides the dock, the window stays closed.
function W.Dismiss(owner)
	if aside and (not owner or aside.owner == owner) then putAway() end
end

ns.On("PLAYER_REGEN_DISABLED", function()
	if ns.db.window.stays then return end
	W.Close()
	W.Dismiss()
end)

function W.Toggle()
	if W.IsOpen() then W.Close() else W.Open() end
end
Overseer_ToggleWindow = W.Toggle

function W.OpenAddon(name)
	local family = ns.Addons.Family(name)
	if not family then return end
	ns.AddonsPage.chosen = family
	W.Open("addons")
	ns.AddonsPage.Reveal()
end

function W.Rebuild()
	local open, id = W.IsOpen(), W.current
	if frame then frame:Hide() end
	W.Dismiss()
	frame, dock, W.dock = nil, nil, nil
	for _, page in ipairs(W.pages) do page.frame, page.button = nil, nil end
	if open then W.Open(id) end
end

for _, signal in ipairs({ "JOURNAL", "ADDONS", "GRAPHICS", "BUTTONS", "PLACE", "METER", "TRIAL", "TRIAL_START" }) do
	ns.Listen(signal, W.Refresh)
end
