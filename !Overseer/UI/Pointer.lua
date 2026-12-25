local folder, ns = ...
local K, L, O = ns.Kit, ns.L, ns.Owner
local Read = ns.Read

-- Frame picker: names the addon behind the frame under the cursor. Ctrl pins the card, Escape exits.
local T = { hidden = {} }
ns.Pointer = T

local card, outline
local current, currentOwner
local pinned = false

----------------------------------------------------------------------------------------------------
-- Tooltip lines. Hooked on first use only.
----------------------------------------------------------------------------------------------------

local lineOwners, watching = {}, false

local function noteLine(tooltip)
	if not T.active or pinned then return end
	local n = Read(tooltip, "NumLines")
	if n then lineOwners[n] = O.Nearest(debugstack(3, 8, 0)) end
end

local function watchLines()
	if watching then return end
	watching = true
	hooksecurefunc(GameTooltip, "AddLine", noteLine)
	hooksecurefunc(GameTooltip, "AddDoubleLine", noteLine)
	GameTooltip:HookScript("OnTooltipCleared", function()
		if not pinned then wipe(lineOwners) end
	end)
end

-- "Addon (2 lines), Other (1 line)"
local function tooltipSummary()
	if not Read(GameTooltip, "IsShown") then return nil end
	local order, count = {}, {}
	for i = 1, Read(GameTooltip, "NumLines") or 0 do
		local owner = lineOwners[i]
		if owner and owner ~= ns.GAME then
			if not count[owner] then order[#order + 1] = owner end
			count[owner] = (count[owner] or 0) + 1
		end
	end
	if #order == 0 then return nil end
	local parts = {}
	for i, owner in ipairs(order) do parts[i] = O.Title(owner) .. " (" .. ns.Count(count[owner], "LINES") .. ")" end
	return L.TIP_LINES:format(table.concat(parts, ", ")), order
end

----------------------------------------------------------------------------------------------------

local function place(frame, x, y)
	frame:ClearAllPoints()
	frame:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", x, y)
end

-- Rect in UIParent units. Never anchor to the target: that could taint protected frames.
local function rectOf(frame)
	local left, bottom, width, height = Read(frame, "GetRect")
	local scale = Read(frame, "GetEffectiveScale")
	if not left or not height or not scale then return nil end
	scale = scale / UIParent:GetEffectiveScale()
	return left * scale, bottom * scale, width * scale, height * scale
end

local function kindOf(frame)
	if (Read(frame, "GetEffectiveAlpha") or Read(frame, "GetAlpha") or 1) < 0.05 then return L.KIND_INVISIBLE end
	local type = Read(frame, "GetObjectType")
	if type == "Button" or type == "CheckButton" then return L.KIND_BUTTON end
	return L.KIND_WINDOW
end

-- Topmost ancestor of the same owner.
local function wholeWindow(frame, owner)
	local best, widest = frame, UIParent:GetWidth() * 0.95
	while frame and frame ~= UIParent and frame ~= Minimap do
		-- Skip fullscreen and unsized containers, hiding one would hide everything the addon shows.
		if O.OfFrame(frame) == owner and (select(3, rectOf(frame)) or widest) < widest then best = frame end
		frame = Read(frame, "GetParent")
	end
	return best
end

local function build()
	if outline then outline:Hide() end
	outline = CreateFrame("Frame", nil, UIParent)
	outline:SetFrameStrata("TOOLTIP")
	outline.fill = outline:CreateTexture(nil, "BACKGROUND")
	outline.fill:SetAllPoints()
	outline.fill:SetColorTexture(1, 0.78, 0.25, 0.14)
	for _, side in ipairs({ { "TOPLEFT", "TOPRIGHT" }, { "BOTTOMLEFT", "BOTTOMRIGHT" }, { "TOPLEFT", "BOTTOMLEFT" }, { "TOPRIGHT", "BOTTOMRIGHT" } }) do
		local edge = outline:CreateTexture(nil, "OVERLAY")
		edge:SetPoint(side[1])
		edge:SetPoint(side[2])
		edge:SetColorTexture(1, 0.82, 0.30, 0.95)
		if side[1]:sub(1, 3) == side[2]:sub(1, 3) then edge:SetHeight(2) else edge:SetWidth(2) end
	end

	card = CreateFrame("Frame", "OverseerPointerCard", UIParent)
	card:SetFrameStrata("TOOLTIP")
	card:SetFrameLevel(outline:GetFrameLevel() + 10)
	card:SetClampedToScreen(true)
	card:Hide()
	K.Surface(card, "tip")
	card.icon = card:CreateTexture(nil, "ARTWORK")
	card.icon:SetSize(40, 40)
	card.icon:SetPoint("TOPLEFT", 16, -16)
	card.title = K.Text(card, "big", nil, 250)
	card.title:SetPoint("TOPLEFT", 68, -15)
	card.kind = K.Text(card, "soft", nil, 250)
	card.kind:SetPoint("TOPLEFT", card.title, "BOTTOMLEFT", 0, -3)
	card.more = K.Text(card, "plain", nil, 302)
	card.hint = K.Text(card, "plain", nil, 302)
	card.hint:SetTextColor(unpack(K.GOLD))
	card.open = K.Button(card, L.MORE, function()
		local owner = currentOwner
		T.Stop()
		ns.Window.OpenAddon(owner)
	end, true)
	card.hide = K.Button(card, L.HIDE_WINDOW, function()
		T.Hide(wholeWindow(current, currentOwner), currentOwner)
		T.Stop()
	end)
	card.hide.tipTitle, card.hide.tipText = L.HIDE_WINDOW, L.HIDDEN_NOTE
	card.settings = K.Button(card, L.ITS_SETTINGS, function()
		local owner = currentOwner
		T.Stop()
		O.OpenSettings(owner)
	end)
	card.close = K.CloseButton(card, function() T.Stop(true) end, L.CLOSE)
	card.close:SetPoint("TOPRIGHT", -8, -8)
	card:SetScript("OnHide", function() T.Stop(true) end)
	K.CloseOnEscape("OverseerPointerCard", card)
end

local function describe(frame)
	local owner, guess
	if frame then owner, guess = O.OfFrame(frame) end
	currentOwner = owner
	O.SetIcon(card.icon, owner)
	local summary, authors = tooltipSummary()
	if not frame then
		card.title:SetText(L.POINT_START)
		card.kind:SetText(L.POINT_START_NOTE)
		K.SetIcon(card.icon, "lens")
	else
		card.title:SetText(O.Title(owner))
		card.kind:SetText(guess and L.KIND_GUESS or kindOf(frame))
		if owner == ns.GAME and authors then
			-- Blizzard tooltip with addon lines: point at the addon.
			currentOwner = authors[1]
		end
	end
	card.more:SetText(summary or "")
	card.hint:SetText(pinned and L.POINT_AGAIN or L.POINT_HINT)

	local real = currentOwner and currentOwner ~= ns.GAME
	local calm = not ns.InCombat()
	local y = math.max(card.title:GetStringHeight() + card.kind:GetStringHeight() + 21, 58)
	if summary then
		card.more:SetPoint("TOPLEFT", 16, -y - 6)
		y = y + card.more:GetStringHeight() + 10
	end
	card.close:SetShown(pinned)
	card.open:SetShown(pinned and real)
	card.settings:SetShown(pinned and real and calm and O.HasSettings(currentOwner))
	card.hide:SetShown(pinned and real and calm and owner ~= folder and owner == currentOwner and not Read(wholeWindow(frame, owner), "IsProtected"))
	if pinned then
		local x = 16
		for _, button in ipairs({ card.open, card.settings, card.hide }) do
			if button:IsShown() then
				if x + button:GetWidth() > 330 then
					x = 16
					y = y + 36
				end
				button:ClearAllPoints()
				button:SetPoint("TOPLEFT", x, -y - 8)
				x = x + button:GetWidth() + 8
			end
		end
		y = y + (real and 42 or 4)
	end
	card.hint:SetPoint("TOPLEFT", 16, -y - 6)
	y = y + card.hint:GetStringHeight() + 6
	card:SetSize(334, y + 14)
end

----------------------------------------------------------------------------------------------------
-- Click-through content (HUD arcs, texts, models, textures on Blizzard frames) is not reported by GetMouseFoci.
-- Walk all frames in small slices and hit-test their regions.
----------------------------------------------------------------------------------------------------

local BUDGET, PAUSE = 1.5, 1
-- Pixels a frame may move between two scans and still be found.
local SLACK = 60
local drawn, found, at, nextRound = {}, {}, nil, 0

-- Rect in screen pixels, same as GetCursorPosition.
local function pixelsOf(object)
	local left, bottom, width, height = Read(object, "GetRect")
	local scale = Read(object, "GetEffectiveScale")
	if left and bottom and width and height and scale then return left * scale, bottom * scale, width * scale, height * scale end
end

-- The union rect is a cheap early-out before testing single regions.
local function remember(host, frame, regions)
	local entry = { host = host, frame = frame, regions = regions }
	for _, region in ipairs(regions) do
		local left, bottom, width, height = pixelsOf(region)
		if left then
			entry.left, entry.bottom = math.min(entry.left or left, left - SLACK), math.min(entry.bottom or bottom, bottom - SLACK)
			entry.right, entry.top = math.max(entry.right or 0, left + width + SLACK), math.max(entry.top or 0, bottom + height + SLACK)
		end
	end
	if entry.left then found[#found + 1] = entry end
end

local function note(frame)
	local owner = O.OfFrame(frame)
	if not owner or owner == folder then return end
	local regions = { frame:GetRegions() }
	if owner ~= ns.GAME then
		-- Models have no regions.
		if Read(frame, "IsObjectType", "Model") or Read(frame, "IsObjectType", "ModelScene") then regions[#regions + 1] = frame end
		remember(frame, frame, regions)
		return
	end
	-- Regions that an addon created on a Blizzard frame.
	for _, region in ipairs(regions) do
		local author = O.OfFrame(region)
		if author and author ~= ns.GAME and author ~= folder then remember(frame, region, { region }) end
	end
end

local function gather()
	if not at and GetTime() < nextRound then return end
	local stop = debugprofilestop() + BUDGET
	repeat
		if at then at = EnumerateFrames(at) else at = EnumerateFrames() end
		if not at then
			drawn, found, nextRound = found, {}, GetTime() + PAUSE
			return
		end
		if not Read(at, "IsForbidden") and Read(at, "IsVisible") then note(at) end
	until debugprofilestop() > stop
end

local function seen(object, method)
	return Read(object, "IsVisible") and (Read(object, method) or 1) >= 0.05
end

-- Smallest hit wins; fullscreen textures are ignored.
local function drawnUnderMouse()
	local x, y = GetCursorPosition()
	local widest = UIParent:GetWidth() * UIParent:GetEffectiveScale() * 0.9
	local frame, part, least, host
	for _, entry in ipairs(drawn) do
		if x >= entry.left and x <= entry.right and y >= entry.bottom and y <= entry.top and seen(entry.host, "GetEffectiveAlpha") then
			for _, region in ipairs(entry.regions) do
				local left, bottom, width, height = pixelsOf(region)
				if left then
					local size = width * height
					if size > 1 and width < widest and (not least or size < least) and x >= left and x <= left + width
						and y >= bottom and y <= bottom + height and seen(region, "GetAlpha") then
						frame, part, least, host = entry.frame, region, size, entry.host
					end
				end
			end
		end
	end
	return frame, part, least, host
end

local LAYERS = { BACKGROUND = 1, LOW = 2, MEDIUM = 3, HIGH = 4, DIALOG = 5, FULLSCREEN = 6, FULLSCREEN_DIALOG = 7, TOOLTIP = 8 }

-- GetMouseFoci returned a Blizzard frame. Is our hit above it, or is that frame empty?
local function covers(host, size, frame)
	if frame == host then return true end
	if (Read(frame, "GetNumRegions") or 0) == 0 and (Read(frame, "GetNumChildren") or 0) == 0 then return true end
	local _, _, width, height = Read(frame, "GetRect")
	local scale = Read(frame, "GetEffectiveScale")
	if not width or not height or not scale or size >= width * height * scale * scale then return false end
	local a, b = LAYERS[Read(host, "GetFrameStrata") or 0] or 0, LAYERS[Read(frame, "GetFrameStrata") or 0] or 0
	if a ~= b then return a > b end
	return (Read(host, "GetFrameLevel") or 0) > (Read(frame, "GetFrameLevel") or 0)
end

local function aim()
	local foci = GetMouseFoci and GetMouseFoci()
	local frame = foci and foci[1]
	if frame == WorldFrame or frame == UIParent or frame == ns.Window.dock then frame = nil end
	if frame and Read(frame, "IsForbidden") then return nil end
	if frame and O.OfFrame(frame) ~= ns.GAME then return frame, frame end
	local other, part, size, host = drawnUnderMouse()
	if other and (not frame or covers(host, size, frame)) then return other, part end
	return frame, frame
end

local function follow()
	local scale = UIParent:GetEffectiveScale()
	local x, y = GetCursorPosition()
	x, y = x / scale, y / scale
	local right = x + 24 + card:GetWidth() < UIParent:GetWidth()
	place(card, right and x + 24 or x - 24 - card:GetWidth(), y - card:GetHeight() - 16)
end

local waited = 0
local function onUpdate(_, elapsed)
	if pinned then return end
	follow()
	gather()
	waited = waited + elapsed
	if waited < 0.08 then return end
	waited = 0
	local frame, part = aim()
	current = frame
	describe(frame)
	local x, y, w, h
	if part then x, y, w, h = rectOf(part) end
	outline:SetShown(x ~= nil)
	if x then
		place(outline, x, y)
		outline:SetSize(math.max(w, 2), math.max(h, 2))
	end
end

local function pin()
	if not current and not currentOwner then return end
	pinned = true
	describe(current)
	card:EnableMouse(true)
	K.Animate(card, "pop", 0.22, function(t) card:SetAlpha(0.55 + 0.45 * t) end)
end

function T.Start()
	if ns.MustHide() then
		ns.Print(L.NOT_IN_COMBAT)
		return
	end
	if not card then build() end
	watchLines()
	T.active, pinned, current = true, false, nil
	ns.Window.StepAside("point", L.POINT_START)
	-- Let menus fade out first.
	waited = -0.15
	wipe(lineOwners)
	drawn, found, at, nextRound = {}, {}, nil, 0
	card:EnableMouse(false)
	card:SetScript("OnUpdate", onUpdate)
	describe(nil)
	follow()
	K.FadeIn(card, 0.15)
end

-- back: cancelled, so reopen the window. Otherwise keep it closed to show the result.
function T.Stop(back)
	if not T.active then return end
	T.active, pinned, current = false, false, nil
	card:SetScript("OnUpdate", nil)
	card:Hide()
	outline:Hide()
	drawn, found, at = {}, {}, nil
	if back then ns.Window.Return("point") else ns.Window.Dismiss("point") end
end

function T.Reset()
	T.Stop()
	card = nil
end

function T.Toggle()
	if T.active then T.Stop(true) else T.Start() end
end
Overseer_Point = T.Toggle

ns.On("MODIFIER_STATE_CHANGED", function(key, down)
	if not T.active or down ~= 1 or key ~= "LCTRL" and key ~= "RCTRL" then return end
	if pinned then
		pinned = false
		card:EnableMouse(false)
	else
		pin()
	end
end)

-- Hiding windows and opening settings is blocked in combat: a pinned card shows or drops those buttons.
local function fightChanged()
	if not T.active then return end
	if ns.MustHide() then T.Stop() elseif pinned then describe(current) end
end
ns.On("PLAYER_REGEN_DISABLED", fightChanged)
ns.On("PLAYER_REGEN_ENABLED", fightChanged)

----------------------------------------------------------------------------------------------------
-- Hide until reload
----------------------------------------------------------------------------------------------------

function T.Hide(frame, owner)
	if ns.InCombat() or not frame or Read(frame, "IsProtected") then return end
	if not pcall(frame.Hide, frame) then return end
	local entry = { frame = frame, owner = owner }
	table.insert(T.hidden, entry)
	K.Toast("lens", L.HIDDEN:format(O.Title(owner)), L.HIDDEN_NOTE, L.BRING_BACK, function() T.BringBack(entry) end, 12)
	ns.Say("JOURNAL")
end

function T.BringBack(entry)
	ns.AfterCombat(entry, function()
		pcall(entry.frame.Show, entry.frame)
		-- Another addon may refuse the Show.
		if Read(entry.frame, "IsShown") == false then return end
		for i = #T.hidden, 1, -1 do
			if T.hidden[i] == entry then table.remove(T.hidden, i) end
		end
		ns.Say("JOURNAL")
	end)
end

-- Outlines all visible frames of an addon for 4 seconds.
local outlines, fading = {}, nil
function T.ShowAll(family, done)
	local mine = {}
	for _, name in ipairs(family.members) do mine[name] = true end
	local found = 0
	for _, parent in ipairs({ UIParent, Minimap }) do
		for _, frame in ipairs({ parent:GetChildren() }) do
			if found < 40 and Read(frame, "IsVisible") then
				local x, y, w, h = rectOf(frame)
				if x and w > 4 and h > 4 and w < UIParent:GetWidth() * 0.95 and mine[O.OfFrame(frame) or 0] then
					found = found + 1
					local mark = outlines[found]
					if not mark then
						mark = CreateFrame("Frame", nil, UIParent)
						mark:SetFrameStrata("TOOLTIP")
						K.Surface(mark, "card_hot"):SetAlpha(0.75)
						outlines[found] = mark
					end
					place(mark, x, y)
					mark:SetSize(math.max(w, 12), math.max(h, 12))
					K.FadeIn(mark, 0.25, found * 0.03)
				end
			end
		end
	end
	if fading then fading:Cancel() end
	for i = found + 1, #outlines do K.FadeOut(outlines[i], 0.2) end
	fading = found > 0 and C_Timer.NewTimer(4, function()
		for i = 1, #outlines do K.FadeOut(outlines[i], 0.4) end
		if done then done() end
	end) or nil
	return found
end
