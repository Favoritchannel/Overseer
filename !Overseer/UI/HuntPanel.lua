local _, ns = ...
local K, L, O, H = ns.Kit, ns.L, ns.Owner, ns.Hunt

-- Prompt shown after each reload of the addon search.
local panel

local function build()
	panel = CreateFrame("Frame", nil, UIParent)
	panel:SetSize(456, 196)
	panel:SetPoint("TOP", 0, -130)
	panel:SetFrameStrata("DIALOG")
	panel:SetClampedToScreen(true)
	panel:EnableMouse(true)
	panel:SetMovable(true)
	panel:RegisterForDrag("LeftButton")
	panel:SetScript("OnDragStart", panel.StartMoving)
	panel:SetScript("OnDragStop", panel.StopMovingOrSizing)
	K.Surface(panel, "tip")
	K.Icon(panel, "target", 54):SetPoint("TOPLEFT", 18, -18)
	panel.title = K.Text(panel, "head", nil, 350)
	panel.title:SetPoint("TOPLEFT", 84, -20)
	panel.text = K.Text(panel, "plain", nil, 350)
	panel.text:SetPoint("TOPLEFT", panel.title, "BOTTOMLEFT", 0, -7)
	panel.first = K.Button(panel, "", function() panel.onFirst() end)
	panel.first:SetPoint("BOTTOMLEFT", 20, 20)
	panel.second = K.Button(panel, "", function() panel.onSecond() end)
	panel.second:SetPoint("LEFT", panel.first, "RIGHT", 8, 0)
	panel.stop = K.Button(panel, L.HUNT_STOP, function()
		H.Stop()
		ReloadUI()
	end)
	panel.stop:SetPoint("BOTTOMRIGHT", -20, 20)
	panel.stop.tipTitle, panel.stop.tipText = L.HUNT_STOP, L.HUNT_STOP_TIP
end

local function show()
	local hunt = H.State()
	if not hunt then
		if panel then panel:Hide() end
		return
	end
	if not panel then build() end
	if hunt.found then
		panel.title:SetText(L.HUNT_FOUND:format(O.Title(hunt.found)))
		panel.text:SetText(L.HUNT_FOUND_TEXT)
		panel.first:SetLabel(L.HUNT_TURN_OFF)
		panel.second:SetLabel(L.HUNT_LEAVE)
		panel.onFirst = function()
			H.Finish(true)
			ReloadUI()
		end
		panel.onSecond = function()
			H.Finish(false)
			ReloadUI()
		end
		panel.stop:Hide()
	else
		panel.title:SetText(L.HUNT_ASK)
		panel.text:SetText(L.HUNT_STEP:format(hunt.step, math.max(hunt.total, hunt.step), ns.Count(#hunt.suspects, "SUSPECTS")))
		panel.first:SetLabel(L.HUNT_YES)
		panel.second:SetLabel(L.HUNT_NO)
		local function answer(still)
			if H.Answer(still) then ReloadUI() else show() end
		end
		panel.onFirst = function() answer(true) end
		panel.onSecond = function() answer(false) end
		panel.stop:Show()
	end
	panel:SetHeight(panel.title:GetStringHeight() + panel.text:GetStringHeight() + 108)
	K.FadeIn(panel, 0.25)
end

function H.Reset()
	if not panel then return end
	panel:Hide()
	panel = nil
	H.Show()
end

function H.Show()
	ns.AfterCombat("hunt", show)
end

ns.On("PLAYER_REGEN_DISABLED", function()
	if panel and panel:IsShown() then
		panel:Hide()
		H.Show()
	end
end)
