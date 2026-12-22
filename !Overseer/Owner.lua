local folder, ns = ...
local Plain, Read, Call = ns.Plain, ns.Read, ns.Call

-- Maps stack traces, names and frames to addons. Owner is a folder name, ns.GAME for Blizzard UI, nil if unknown.
local O = {}
ns.Owner = O
ns.GAME = "*game"

local PATH = "[Ii]nterface[\\/]+[Aa]dd[Oo]ns[\\/]+([^\\/%]\"]+)[\\/]([^%]\"\n]*)"

-- Blizzard helpers called by addons to add tooltip lines; skip to the caller.
local function isHelper(rest)
	return rest:find("SharedTooltipTemplates%.lua") ~= nil
end

local function isGame(name)
	return name:find("^Blizzard_") ~= nil
end

-- First file in the stack that is not ours.
function O.Nearest(stack)
	stack = Plain(stack)
	if type(stack) ~= "string" then return nil end
	for name, rest in stack:gmatch(PATH) do
		if name ~= folder and not (isGame(name) and isHelper(rest)) then
			return isGame(name) and ns.GAME or name
		end
	end
end

local function isLibrary(path)
	path = path:lower()
	return path:find("libs?[\\/]") ~= nil or path:find("librar") ~= nil or path:find("^ace") ~= nil
end

-- Skips Blizzard code and embedded libraries. The folder that hosts a shared library is only used as a fallback.
function O.NearestAddon(stack)
	stack = Plain(stack)
	if type(stack) ~= "string" then return nil end
	local game, host
	for name, rest in stack:gmatch(PATH) do
		if isGame(name) then
			game = true
		elseif name ~= folder then
			if not isLibrary(rest) then return name end
			host = host or name
		end
	end
	return host or game and ns.GAME or nil, host ~= nil
end

-- Fuzzy match: window titles and button names rarely equal the folder name.
local byName
local function squash(text)
	return (O.Strip(text):lower():gsub("[%s%p]", ""))
end

function O.Match(text)
	text = Plain(text)
	if type(text) ~= "string" then return nil end
	if not byName then
		byName = {}
		for i = 1, C_AddOns.GetNumAddOns() do
			local name, title = C_AddOns.GetAddOnInfo(i)
			if title and title ~= "" then
				local key = squash(title)
				byName[key] = byName[key] or name
			end
		end
		for i = 1, C_AddOns.GetNumAddOns() do
			local name = C_AddOns.GetAddOnInfo(i)
			byName[squash(name)] = name
		end
		byName[""] = nil
	end
	local key = squash(text)
	return byName[key] or byName[(key:gsub("minimapbutton$", ""):gsub("minimapicon$", ""):gsub("minimap$", ""))]
end

-- AceGUI windows carry the owning addon's name in userdata.
local function aceOwner(frame)
	local widget = rawget(frame, "obj")
	local data = type(widget) == "table" and rawget(widget, "userdata")
	return type(data) == "table" and O.Match(data.appName) or nil
end

-- Placeholder buttons that addons create on behalf of another addon's button.
local function standIn(name)
	for at in name:gmatch("_()") do
		local original = _G[name:sub(at)]
		if type(original) == "table" and Read(original, "GetObjectType") then return (O.OfFrame(original)) end
	end
end

-- Returns owner, isGuess. A guess means the frame comes from a shared library.
function O.OfFrame(frame)
	local library, game
	for _ = 1, 20 do
		if not frame or frame == UIParent or frame == WorldFrame then break end
		if Read(frame, "IsForbidden") then return ns.GAME end
		local ace = aceOwner(frame)
		if ace then return ace end
		local parent = Read(frame, "GetParent")
		local where = Read(frame, "GetSourceLocation")
		local name, rest
		if type(where) == "string" then name, rest = where:match(PATH) end
		local own = Read(frame, "GetName")
		local dataName = type(own) == "string" and own:match("^LibDBIcon10_(.+)$")
		if dataName then
			local match = O.Match(dataName) or standIn(dataName)
			if match then return match end
		end
		if name and isGame(name) then
			-- A named Blizzard frame stays Blizzard's even if an addon has reparented it. Unnamed children, or
			-- ones named after the parent, may come from a template used by an addon.
			local parentName = Read(parent, "GetName")
			local fromParent = type(own) == "string" and type(parentName) == "string" and own:sub(1, #parentName) == parentName
			if type(own) == "string" and not fromParent then return ns.GAME end
			game = true
		elseif name then
			if not isLibrary(rest) then return name end
			library = library or name
		end
		frame = parent
	end
	if library then return library, true end
	if game then return ns.GAME end
end

function O.Strip(text)
	text = Plain(text)
	if type(text) ~= "string" then return "" end
	return (text:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|cn.-:", ""):gsub("|r", ""):gsub("|T.-|t", ""):gsub("|A.-|a", "")
		:gsub("^%s+", ""):gsub("%s+$", ""))
end

local titles = {}
function O.Title(owner)
	if not owner then return ns.L.UNKNOWN end
	if owner == ns.GAME then return ns.L.GAME end
	local title = titles[owner]
	if not title then
		title = O.Strip(Call(C_AddOns.GetAddOnTitle, owner))
		if title == "" then title = owner end
		titles[owner] = title
	end
	return title
end

ns.DEFAULT_ICON = "Interface\\Icons\\INV_Misc_QuestionMark"
ns.GAME_ICON = "Interface\\Icons\\INV_Misc_Book_09"

function O.SetIcon(texture, owner)
	texture:SetTexCoord(0, 1, 0, 1)
	if owner == ns.GAME then
		texture:SetTexture(ns.GAME_ICON)
	elseif owner then
		local atlas = Call(C_AddOns.GetAddOnMetadata, owner, "IconAtlas")
		if atlas then
			texture:SetAtlas(atlas)
		else
			local file = Call(C_AddOns.GetAddOnMetadata, owner, "IconTexture")
			texture:SetTexture(tonumber(file) or file or "Interface\\Icons\\INV_Misc_Gear_01")
		end
	else
		texture:SetTexture(ns.DEFAULT_ICON)
	end
end

-- Settings category id per addon, captured on registration.
local pages = {}
if Settings and Settings.RegisterAddOnCategory then
	hooksecurefunc(Settings, "RegisterAddOnCategory", function(category)
		local owner, viaLibrary = O.NearestAddon(debugstack(2, 12, 12))
		owner = O.Match(Read(category, "GetName")) or not viaLibrary and owner
		local id = Read(category, "GetID")
		if owner and owner ~= ns.GAME and type(id) == "number" and not pages[owner] then pages[owner] = id end
	end)
end

function O.HasSettings(owner)
	return pages[owner] ~= nil
end

-- The compartment function usually does the same as the minimap button.
local function entryOf(owner)
	local name = Call(C_AddOns.GetAddOnMetadata, owner, "AddonCompartmentFunc")
	local entry = type(name) == "string" and _G[name]
	return type(entry) == "function" and entry or nil
end

function O.CanOpen(owner)
	return entryOf(owner) ~= nil or O.HasSettings(owner)
end

function O.Open(owner)
	local entry = entryOf(owner)
	if not entry then return O.OpenSettings(owner) end
	xpcall(function() entry(owner, "LeftButton") end, geterrorhandler())
	return true
end

function O.OpenSettings(owner)
	if pages[owner] and not ns.InCombat() then
		Settings.OpenToCategory(pages[owner])
		return true
	end
end
