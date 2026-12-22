local _, ns = ...
local L = ns.L

-- Blizzard options page: just a button that opens our own settings.
ns.Listen("READY", function()
	if not Settings or not Settings.RegisterVerticalLayoutCategory then return end
	local category = Settings.RegisterVerticalLayoutCategory("Overseer")
	local T = ns.GameText
	SettingsPanel:GetLayout(category):AddInitializer(CreateSettingsButtonInitializer("Overseer", T(L.OPEN), function()
		if ns.InCombat() then
			ns.Print(L.NOT_IN_COMBAT)
			return
		end
		HideUIPanel(SettingsPanel)
		ns.Window.Open("settings")
	end, T(L.OPEN_TIP), true))
	Settings.RegisterAddOnCategory(category)
end)
