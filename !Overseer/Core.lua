local folder, ns = ...
ns.folder = folder
ns.L = {}
ns.locales = {}

-- Secret values raise an error when compared or formatted. Everything read from the client goes through Plain or
-- Read.
local isSecret = issecretvalue or function() return false end

function ns.Plain(value)
	if isSecret(value) then return nil end
	return value
end
local Plain = ns.Plain

function ns.Read(object, method, ...)
	local f = object and object[method]
	if not f then return nil end
	local ok, a, b, c, d = pcall(f, object, ...)
	if ok then return Plain(a), Plain(b), Plain(c), Plain(d) end
end

function ns.Call(f, ...)
	if not f then return nil end
	local ok, a, b, c, d = pcall(f, ...)
	if ok then return Plain(a), Plain(b), Plain(c), Plain(d) end
end

-- Game events and internal messages
local hub = CreateFrame("Frame")
local gameEvents, signals = {}, {}

function ns.On(event, handler)
	local list = gameEvents[event]
	if not list then
		list = {}
		gameEvents[event] = list
		-- Unknown events raise an error; the feature is simply unavailable then.
		if not pcall(hub.RegisterEvent, hub, event) then return false end
	end
	list[#list + 1] = handler
	return true
end

hub:SetScript("OnEvent", function(_, event, ...)
	local list = gameEvents[event]
	for i = 1, #list do list[i](...) end
end)

function ns.Listen(signal, handler)
	local list = signals[signal]
	if not list then
		list = {}
		signals[signal] = list
	end
	list[#list + 1] = handler
end

function ns.Say(signal, ...)
	local list = signals[signal]
	if not list then return end
	for i = 1, #list do list[i](...) end
end

ns.DEFAULTS = {
	lang = "auto",
	fonts = {},
	goal = 60,
	mode = { world = "own", city = "own", dungeon = "own", raid = "own", pvp = "own" },
	custom = {},
	learned = {},
	keep = {},
	mute = {},
	watch = { chat = true, sound = true },
	buttons = { gather = true, hover = true, names = false, others = true, state = {}, favorites = {} },
	map = { shown = true, angle = 200, badge = "all" },
	bag = { shown = true },
	meter = { on = false, graph = true, locked = false, scale = 1 },
	sets = {},
	allCharacters = false,
	greeted = false,
	motion = true,
	updates = true,
	window = { scale = 1, stays = true },
}

-- Fills in missing keys and replaces values of the wrong type.
function ns.FillDefaults(saved, defaults)
	if type(saved) ~= "table" then saved = {} end
	for key, value in pairs(defaults) do
		if type(value) == "table" then
			saved[key] = ns.FillDefaults(saved[key], value)
		elseif type(saved[key]) ~= type(value) then
			saved[key] = value
		end
	end
	return saved
end

-- Shown in their own language.
ns.LANGUAGES = {
	{ "en", "English" }, { "de", "Deutsch" }, { "fr", "Français" }, { "es", "Español" }, { "pt", "Português" }, { "it", "Italiano" },
	{ "pl", "Polski" }, { "uk", "Українська" }, { "ru", "Русский" },
}
local BY_CLIENT = { deDE = "de", frFR = "fr", esES = "es", esMX = "es", ptBR = "pt", ptPT = "pt", itIT = "it", ruRU = "ru" }

-- The game's menu font lacks Polish letters and cannot be changed on Blizzard's pages, so diacritics are dropped
-- there.
local PLAIN = { ["ą"] = "a", ["ć"] = "c", ["ę"] = "e", ["ł"] = "l", ["ń"] = "n", ["ś"] = "s", ["ź"] = "z", ["ż"] = "z",
	["Ą"] = "A", ["Ć"] = "C", ["Ę"] = "E", ["Ł"] = "L", ["Ń"] = "N", ["Ś"] = "S", ["Ź"] = "Z", ["Ż"] = "Z" }
function ns.GameText(text)
	if ns.lang ~= "pl" then return text end
	return (text:gsub("[\196\197][\128-\191]", PLAIN))
end

function ns.SetLanguage(lang)
	local use = lang
	if use == "auto" then use = BY_CLIENT[GetLocale()] end
	if not ns.locales[use or ""] then use = "en" end
	ns.lang = use
	wipe(ns.L)
	for key, text in pairs(ns.locales.en) do ns.L[key] = text end
	if use ~= "en" then
		for key, text in pairs(ns.locales[use]) do ns.L[key] = text end
	end
	BINDING_HEADER_OVERSEER = "Overseer"
	BINDING_NAME_OVERSEER_POINT = ns.GameText(ns.L.BIND_POINT)
	BINDING_NAME_OVERSEER_WINDOW = ns.GameText(ns.L.BIND_WINDOW)
	BINDING_NAME_OVERSEER_DRAWER = ns.GameText(ns.L.BIND_DRAWER)
	BINDING_NAME_OVERSEER_METER = ns.GameText(ns.L.BIND_METER)
end

-- Plural forms are stored as "one/few/many".
function ns.Count(n, key)
	local one, few, many = strsplit("/", ns.L[key])
	local lang = ns.lang
	local form
	if many then
		local tens, ones = n % 100, n % 10
		-- 21, 31... take the singular in Russian and Ukrainian, but not in Polish.
		if n == 1 or (lang ~= "pl" and ones == 1 and tens ~= 11) then form = one
		elseif ones >= 2 and ones <= 4 and (tens < 12 or tens > 14) then form = few
		else form = many end
	elseif lang == "fr" or lang == "pt" then
		form = n < 2 and one or few
	else
		form = n == 1 and one or few
	end
	return n .. " " .. form
end

-- Decimal comma everywhere except English.
function ns.Number(value, digits)
	local text = ("%." .. (digits or 0) .. "f"):format(value)
	if ns.lang ~= "en" then text = text:gsub("%.", ",") end
	return text
end

function ns.Print(text)
	print("|cffffd100Overseer:|r " .. text)
end

-- PLAYER_REGEN_DISABLED fires slightly before InCombatLockdown() returns true.
local fighting = false
function ns.InCombat()
	return fighting or InCombatLockdown() and true or false
end
ns.On("PLAYER_REGEN_DISABLED", function() fighting = true end)

-- The window and the pointer only read, so the player may keep them in combat.
function ns.MustHide()
	return ns.InCombat() and not ns.db.window.stays
end

-- Runs job now or on PLAYER_REGEN_ENABLED. Jobs are keyed by name, the last one wins.
local waiting = {}
function ns.AfterCombat(name, job)
	if ns.InCombat() then
		waiting[name] = job
	else
		waiting[name] = nil
		job()
	end
end

ns.On("PLAYER_REGEN_ENABLED", function()
	fighting = false
	local jobs = waiting
	waiting = {}
	for _, job in pairs(jobs) do xpcall(job, geterrorhandler()) end
end)

-- Validates what FillDefaults cannot: free-form keys and value ranges.
local MODES = { auto = true, own = true, half = true, light = true, custom = true }
local function mend(db)
	local function drop(list, good)
		for key, value in pairs(list) do
			if not good(value, key) then list[key] = nil end
		end
	end
	local function isTable(value) return type(value) == "table" end
	-- False for NaN and infinity.
	local function isNumber(value) return type(value) == "number" and value - value == 0 end
	local function isText(value) return type(value) == "string" end
	if db.map.badge ~= "error" and db.map.badge ~= "never" then db.map.badge = "all" end
	for _, sized in ipairs({ db.window, db.meter }) do
		if not (sized.scale >= 0.5 and sized.scale <= 2) then sized.scale = 1 end
	end
	if not isNumber(db.goal) or db.goal < 1 then db.goal = ns.DEFAULTS.goal end
	if not isNumber(db.map.angle) then db.map.angle = ns.DEFAULTS.map.angle end
	if not isNumber(db.bag.angle) then db.bag.angle = nil end
	for _, spot in ipairs({ db.window, db.map, db.bag, db.meter }) do
		if not (isNumber(spot.x) and isNumber(spot.y)) then spot.x, spot.y = nil, nil end
	end
	for kind, mode in pairs(db.mode) do
		if not MODES[mode] then db.mode[kind] = "own" end
	end
	local favorites = {}
	for _, key in ipairs(db.buttons.favorites) do
		if isText(key) then favorites[#favorites + 1] = key end
	end
	db.buttons.favorites = favorites
	drop(db.learned, isTable)
	drop(db.custom, isTable)
	drop(db.keep, function(value, key) return isText(value) and isText(key) end)
	drop(db.mute, function(_, key) return isText(key) end)
	drop(db.buttons.state, function(value) return value == "map" or value == "hidden" end)
	local sets = {}
	for _, set in ipairs(db.sets) do
		if isTable(set) and isText(set.name) and isTable(set.on) then sets[#sets + 1] = set end
	end
	db.sets = sets
	for _, custom in pairs(db.custom) do drop(custom, isNumber) end
	for _, place in pairs(db.learned) do
		for _, level in ipairs({ "own", "half", "light" }) do
			local seen = place[level]
			if not (isTable(seen) and isNumber(seen.fps) and isNumber(seen.n)) then place[level] = nil end
		end
		if place.pick ~= "own" and place.pick ~= "half" and place.pick ~= "light" then place.pick = nil end
		if not ns.locales.en["WHY_" .. tostring(place.why)] then place.why = nil end
		if not isTable(place.mine) then place.mine = nil end
		if not isText(place.name) then place.name = nil end
		if not ns.locales.en["KIND_" .. tostring(place.kind)] then place.kind = nil end
		if not MODES[place.mode] then place.mode = nil end
	end
	if isTable(db.lastOwn) then drop(db.lastOwn, isNumber) else db.lastOwn = nil end
end

-- An incomplete search cannot be resumed and would error on every login.
local function mendHunt(hunt)
	if type(hunt) ~= "table" or type(hunt.step) ~= "number" or type(hunt.total) ~= "number" then return nil end
	for _, list in ipairs({ "before", "suspects", "testing", "resting", "cleared" }) do
		if type(hunt[list]) ~= "table" then return nil end
	end
	return hunt
end

ns.On("ADDON_LOADED", function(name)
	if name ~= folder then return end
	OverseerDB = ns.FillDefaults(OverseerDB, ns.DEFAULTS)
	mend(OverseerDB)
	OverseerCharDB = type(OverseerCharDB) == "table" and OverseerCharDB or {}
	OverseerCharDB.hunt = mendHunt(OverseerCharDB.hunt)
	ns.db = OverseerDB
	ns.char = OverseerCharDB
	ns.SetLanguage(ns.db.lang)
	ns.Say("READY")
end)
