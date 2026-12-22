-- A typical player's addons and minimap buttons, shared by the tests and the screen pictures.
return function(client)
	local function add(name, title, cost, more)
		more = more or {}
		more.title, more.cost = title, cost
		more.IconTexture = more.IconTexture or "Interface\\Icons\\" .. name
		more.Version = more.Version or "2.4.1"
		client.addon(name, more)
	end
	add("Mapkeeper", "Mapkeeper", 0.12)
	add("Meterly", "Meterly Damage Meter", 1.34, { hitches = 3, notes = "Counts damage and healing for you and your group." })
	add("Meterly_Skins", "Meterly Skins", 0.01, { needs = { "Meterly" } })
	add("Meterly_Compare", "Meterly Compare", 0.02, { needs = { "Meterly" } })
	add("Platewright", "Platewright: nameplates with a remarkably long and descriptive title for players", 0.92, { AddonCompartmentFunc = "Platewright_Open" })
	function Platewright_Open(name, button) client.clicked = name .. button end
	add("BagLedger", "|cff33ff99Bag|r Ledger", 0.05)
	add("Questline", "Questline", 0.44)
	add("Auctioneerly", "Auctioneerly", 0.03, { on = false })
	add("ChatTailor", "Chat Tailor", 0.07)
	for i = 1, 22 do add("Helper" .. i, "Helper Addon " .. i, i % 4 == 0 and 0 or 0.01 * i, { AddonCompartmentFunc = i <= 5 and "Helper_Open" or nil }) end
	function Helper_Open() error("this addon is broken") end

	local function button(name, owner)
		client.source = "Interface/AddOns/" .. owner .. "/Libs/LibDBIcon-1.0/LibDBIcon-1.0.lua:200"
		local b = CreateFrame("Button", "LibDBIcon10_" .. name, Minimap)
		b:SetSize(31, 31)
		b:SetFrameStrata("MEDIUM") b:SetFixedFrameStrata(true) b:SetFrameLevel(8) b:SetFixedFrameLevel(true)
		b:SetPoint("CENTER", Minimap, "CENTER", 60, #name * 5 - 40)
		b.icon = b:CreateTexture(nil, "BACKGROUND")
		b.icon:SetSize(20, 20)
		b.icon:SetPoint("CENTER")
		b.icon:SetTexture("Interface\\Icons\\" .. owner)
		b:SetScript("OnClick", function() client.clicked = name end)
		client.source = nil
		return b
	end
	for _, name in ipairs({ "Mapkeeper", "Meterly", "BagLedger", "Questline", "ChatTailor", "Helper3", "Helper7" }) do button(name, name) end
end
