local _, ns = ...
local Call = ns.Call

-- Classifies the current location. Resting areas count as open world but are measured separately (Auto.lua).
local P = { kind = "world", key = "world" }
ns.Places = P

P.KINDS = { "world", "city", "dungeon", "raid", "pvp" }

-- uiMapIDs of the capitals, Classic and Retail numbering. IsResting and the map flags do not cover all of them.
local CAPITALS = {
	[1453] = true, [1454] = true, [1455] = true, [1456] = true, [1457] = true, [1458] = true,
	[84] = true, [85] = true, [87] = true, [88] = true, [89] = true, [90] = true,
}

local INSTANCES = { party = "dungeon", scenario = "dungeon", raid = "raid", pvp = "pvp", arena = "pvp" }

local function mapName(id)
	local info = Call(C_Map.GetMapInfo, id)
	return info and ns.Plain(info.name)
end

-- Returns kind, key, name; nil while the map is not known yet.
function P.Look()
	local name, instance, _, _, _, _, _, id = GetInstanceInfo()
	instance = ns.Plain(instance)
	local kind = INSTANCES[instance]
	if kind then
		return kind, kind .. ":" .. tostring(ns.Plain(id) or 0), ns.Plain(name)
	end
	local map = Call(C_Map.GetBestMapForUnit, "player")
	if not map then return nil end
	local at = map
	for _ = 1, 3 do
		if CAPITALS[at] then return "city", "city:" .. at, mapName(at) end
		local info = Call(C_Map.GetMapInfo, at)
		at = info and ns.Plain(info.parentMapID)
		if not at or at == 0 then break end
	end
	if Call(IsResting) then return "town", "town:" .. map, mapName(map) end
	return "world", "world", mapName(map)
end

-- Seconds in a new place before it counts, to ignore riding through.
local STAY = 6
local candidate
local visits = 0
local asking = false

local function settle(kind, key, name, behindScreen)
	candidate = nil
	if kind == P.kind and key == P.key and not behindScreen then
		P.name = name
		return
	end
	P.kind, P.key, P.name = kind, key, name
	ns.Say("PLACE", behindScreen)
end

local look
function look()
	if P.loading then return end
	local kind, key, name = P.Look()
	if not kind then
		if asking then return end
		asking = true
		C_Timer.After(1, function()
			asking = false
			look()
		end)
		return
	end
	if kind == P.kind and key == P.key then
		candidate = nil
		P.name = name
		return
	end
	if candidate == key then return end
	candidate = key
	visits = visits + 1
	local visit = visits
	C_Timer.After(STAY, function()
		if P.loading or candidate ~= key or visit ~= visits then return end
		candidate = nil
		local k, again, n = P.Look()
		if again == key then settle(k, again, n, false) elseif k then look() end
	end)
end

ns.On("LOADING_SCREEN_ENABLED", function()
	P.loading = true
	candidate = nil
	ns.Say("LEAVING")
end)

-- Loading screen is still up.
ns.On("PLAYER_ENTERING_WORLD", function()
	P.loading = true
	local kind, key, name = P.Look()
	-- Instances are always identified, so this is outdoors.
	settle(kind or "world", key or "world", name, true)
	C_Timer.After(15, function()
		if P.loading then P.Arrive() end
	end)
end)

function P.Arrive()
	P.loading = false
	P.arrived = GetTime()
	look()
end
ns.On("LOADING_SCREEN_DISABLED", P.Arrive)

ns.On("ZONE_CHANGED_NEW_AREA", look)
ns.On("ZONE_CHANGED", look)
ns.On("ZONE_CHANGED_INDOORS", look)
ns.On("PLAYER_UPDATE_RESTING", look)
