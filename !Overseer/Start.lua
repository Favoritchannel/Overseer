local _, ns = ...
local K, L = ns.Kit, ns.L

-- Rebuild open windows after a language or font change; the others are created on demand.
local function remake()
	K.CloseMenu()
	ns.Window.Rebuild()
	ns.Meter.Reset()
	ns.Drawer.Reset()
	K.ResetDialogs()
	ns.Pointer.Reset()
	ns.Hunt.Reset()
end

function ns.ChangeLanguage(lang)
	ns.db.lang = lang
	ns.SetLanguage(lang)
	remake()
end

-- Stored per language.
function ns.ChangeFont(id)
	ns.db.fonts[ns.lang] = id
	remake()
end

local function toggleWindow(text)
	text = strtrim(text or ""):lower()
	if text == "who" then ns.Pointer.Start() else ns.Window.Toggle() end
end
SLASH_OVERSEER1 = "/overseer"
SLASH_OVERSEER2 = "/osr"
SlashCmdList.OVERSEER = toggleWindow

-- Once, ten seconds after the first login. Repeated if combat hid it.
local function greet(again)
	if ns.db.greeted and not again then return end
	ns.db.greeted = true
	local addons = ns.Hunt.CountSuspects()
	local text = L.HELLO_TEXT:format(ns.Count(addons, "ADDONS_"))
	local gathered = #ns.Collector.InDrawer()
	if gathered > 0 then text = text .. " " .. L.HELLO_BUTTONS:format(ns.Count(gathered, "BUTTONS")) end
	local toast = K.Toast("eye", L.HELLO, text, L.OPEN, function() ns.Window.Open("overview") end, 25)
	if toast then toast.again = function() greet(true) end end
end

-- One toast for each version, between fights and outside instances. After that only the button in the window.
local function announce()
	local version = ns.Version.Newer()
	if not version or ns.db.toldVersion == version or ns.Places.kind ~= "world" and ns.Places.kind ~= "city" then return end
	ns.AfterCombat("version", function()
		if K.Toast("scroll", L.UPDATE_TITLE, L.UPDATE_TEXT:format(version, ns.Version.mine), L.UPDATE_LINK, ns.Window.CopyLink, 20) then
			ns.db.toldVersion = version
		end
	end)
end
ns.Listen("VERSION", announce)
ns.On("PLAYER_ENTERING_WORLD", function() C_Timer.After(8, announce) end)

-- Lowered values are either left over from a crash or chosen on the character screen. Only the user can tell.
ns.Listen("LOOK_LOST", function()
	C_Timer.After(5, function()
		ns.AfterCombat("look", function()
			if not ns.Graphics.lost then return end
			K.Toast("crystal", L.LOOK_TITLE, L.LOOK_TEXT, L.LOOK_BACK, function() ns.Graphics.AnswerLost(true) end, nil,
				function() ns.Graphics.AnswerLost(false) end)
		end)
	end)
end)

-- Combat hides the toast; ask again.
ns.On("PLAYER_REGEN_ENABLED", function()
	if ns.Graphics.lost then ns.Say("LOOK_LOST") end
end)

ns.On("PLAYER_LOGIN", function()
	ns.MapButton.Show(ns.db.map.shown)
	if ns.db.meter.on then ns.Meter.Show(true) end
	if ns.Hunt.State() then
		C_Timer.After(2, ns.Hunt.Show)
	else
		C_Timer.After(10, function() ns.AfterCombat("greet", greet) end)
	end
end)
