local _, ns = ...
local P = ns.Places
local Call = ns.Call

-- Applies a lower graphics level per place and restores the user's settings. Own values are the upper limit.
-- Settings that cause a hitch wait for a loading screen or for the player to stand still, unless a mode was just
-- picked by hand. Never writes in combat.
local G = { level = "own" }
ns.Graphics = G

-- screen: causes a visible hitch or pop-in.
-- Render scale, textures, antialiasing and display mode are deliberately not managed: too much quality for the
-- gain.
G.SETTINGS = {
	{ id = "ShadowQuality", screen = true },
	{ id = "LiquidDetail", screen = true },
	{ id = "LightMode", screen = true },
	{ id = "ViewDistance", screen = true },
	{ id = "EnvironmentDetail" },
	{ id = "GroundClutter" },
	-- 0 also disables the sparkle on lootable and usable objects.
	{ id = "ParticleDensity", floor = 1 },
	{ id = "SpellDensity" },
	{ id = "SSAO" },
	{ id = "DepthEffects" },
	{ id = "ComputeEffects" },
}

-- CVars the client rewrites together with the setting above. The user may have tuned them, so they are saved and
-- restored too. Where the driver is unclear, the CVar is listed under both.
local DRIVES = {
	ShadowQuality = { "shadowMode", "shadowSoft", "shadowTextureSize", "shadowNumCascades", "shadowBlendCascades" },
	LiquidDetail = { "waterDetail", "rippleDetail", "reflectionMode", "refraction" },
	LightMode = { "giQuality", "clusteredShading" },
	ViewDistance = { "farclip", "horizonStart", "horizonClip", "terrainLodDist", "wmoLodDist" },
	EnvironmentDetail = { "lodObjectCullSize", "lodObjectCullDist", "lodObjectMinSize", "lodObjectFadeScale", "doodadLodScale", "entityLodDist", "wmoLodDist" },
	GroundClutter = { "groundEffectDensity", "groundEffectDist" },
	ParticleDensity = { "particleDensity", "particleMTDensity", "weatherDensity" },
	SpellDensity = {},
	SSAO = { "SSAO" },
	DepthEffects = { "refraction", "sunShafts" },
	ComputeEffects = { "volumeFogLevel", "sunShafts", "giQuality", "clusteredShading" },
}
local fine, FINE = {}, {}
for _, names in pairs(DRIVES) do
	for _, name in ipairs(names) do
		if not fine[name:lower()] then
			fine[name:lower()], fine["raid" .. name:lower()] = name, "RAID" .. name
			FINE[#FINE + 1] = name
		end
	end
end

local managed, screenOnly, order, entries = {}, {}, {}, {}
for _, setting in ipairs(G.SETTINGS) do
	for _, prefix in ipairs({ "graphics", "raidGraphics" }) do
		local cvar = prefix .. setting.id
		managed[cvar:lower()] = cvar
		screenOnly[cvar] = setting.screen
		entries[cvar] = { cvar = cvar, setting = setting, raid = prefix == "raidGraphics" }
		order[#order + 1] = entries[cvar]
	end
end

local function read(cvar)
	return tonumber((Call(C_CVar.GetCVar, cvar)))
end

local function snapshot()
	local own = {}
	for _, entry in ipairs(order) do own[entry.cvar] = read(entry.cvar) end
	for _, name in ipairs(FINE) do
		own[name] = read(name)
		own["RAID" .. name] = read("RAID" .. name)
	end
	return own
end

----------------------------------------------------------------------------------------------------
-- Levels
----------------------------------------------------------------------------------------------------

-- Value of the client's quality level 1.
function G.Lightest(entry)
	local low = Call(GetGraphicsCVarValueForQualityLevel, entry.cvar, 1, entry.raid) or 1
	return math.max(low, entry.setting.floor or 0)
end

function G.ValueFor(entry, level, own)
	if level == "own" or own == nil then return own end
	local light = math.min(own, G.Lightest(entry))
	if level == "half" then return math.ceil((own + light) / 2) end
	return light
end

function G.Own(cvar)
	return G.own and G.own[cvar] or read(cvar)
end

function G.IsOpen(kind)
	return kind == "world" or kind == "city" or kind == "town"
end

-- The client switches to the raid set in raids and battlegrounds.
local function usesRaidSet(kind)
	if Call(C_CVar.GetCVar, "RAIDsettingsEnabled") ~= "1" then return false end
	return kind == "raid" or kind == "pvp" or Call(GetCurrentGraphicsSetting) == 1
end

-- Resting areas follow "world" until they are found to be busy.
function G.ModeKind(kind, key)
	if kind == "town" then
		local learned = ns.db.learned[key]
		return learned and learned.busy and "city" or "world"
	end
	return kind
end

function G.Mode(kind, key)
	local learned = ns.db.learned[key]
	return learned and learned.mode or ns.db.mode[G.ModeKind(kind, key)] or "own"
end

function G.LevelFor(kind, key)
	if G.rival then return "own" end
	local mode = G.Mode(kind, key)
	if mode == "auto" then return ns.Auto.Pick(kind, key) end
	return mode
end

function G.Active()
	for _, mode in pairs(ns.db.mode) do
		if mode ~= "own" then return true end
	end
	for _, learned in pairs(ns.db.learned) do
		if learned.mode and learned.mode ~= "own" then return true end
	end
	return false
end

local function wanted(level)
	local want = {}
	local own = G.own
	local open = G.IsOpen(P.kind)
	local raidToo = usesRaidSet(P.kind)
	local custom = level == "custom" and (ns.db.custom[G.ModeKind(P.kind, P.key)] or {})
	local learned = ns.db.learned[P.key]
	local mine = learned and learned.mine or {}
	for _, entry in ipairs(order) do
		local value = own[entry.cvar]
		if value and level ~= "own" and (not entry.raid or raidToo) and (custom or not mine[entry.setting.id]) then
			if custom then
				value = math.min(custom[entry.setting.id] or value, value)
			elseif not (open and entry.setting.screen) then
				value = G.ValueFor(entry, level, value)
			end
		end
		want[entry.cvar] = value
	end
	return want
end

----------------------------------------------------------------------------------------------------
-- Writing, one CVar per tick
----------------------------------------------------------------------------------------------------

local queue = {}
local ticker
local STEP = 0.4
local STILL, STILL_LONG = 2, 4
local movedAt = 0

local function standing()
	if Call(IsPlayerMoving) or Call(UnitOnTaxi, "player") or (Call(GetUnitSpeed, "player") or 0) > 0 then
		movedAt = GetTime()
	end
	return GetTime() - movedAt
end

local function write(step)
	ns.WriteCVar(step.cvar, step.value)
	G.wroteAt = GetTime()
end

local function queueFine()
	for _, name in ipairs(FINE) do
		for _, cvar in ipairs({ name, "RAID" .. name }) do
			local mine = G.own[cvar]
			if mine and read(cvar) ~= mine then
				queue[#queue + 1] = { cvar = cvar, value = mine, fine = true }
			end
		end
	end
end

local function finish()
	if ticker then
		ticker:Cancel()
		ticker = nil
	end
	-- Drop the saved values only after every one of them has been restored.
	if G.level == "own" and G.own then
		local back = true
		for _, entry in ipairs(order) do
			local mine = G.own[entry.cvar]
			if mine and read(entry.cvar) ~= mine then back = false end
		end
		if back then G.own = nil end
	end
	ns.Say("GRAPHICS")
end

function G.IsLowered(cvar)
	return G.own ~= nil and managed[cvar] ~= nil
end

-- User's value of a lowered CVar, nil if it is not lowered.
function G.OwnValue(cvar)
	return G.own and G.own[managed[cvar] or fine[cvar]]
end

local function forget(name)
	G.own[name] = nil
	for i = #queue, 1, -1 do
		if queue[i].cvar == name then table.remove(queue, i) end
	end
end

-- A value set from outside replaces the saved one.
function G.NoteOwn(cvar, value)
	local name = managed[cvar] or fine[cvar]
	value = tonumber(value)
	if not G.own or not name or not value then return end
	forget(name)
	G.own[name] = value
	local entry = entries[name]
	if not entry then return end
	-- The client has just updated the driven CVars; the saved ones are stale.
	for _, driven in ipairs(DRIVES[entry.setting.id]) do forget((entry.raid and "RAID" or "") .. driven) end
end

-- The quality slider only writes CVars that change, then itself. For lowered CVars that already match, the choice
-- would be missed, so take over all of them.
local function chooseQuality(raid)
	if not G.own then return end
	for _, entry in ipairs(order) do
		if entry.raid == raid then G.NoteOwn(entry.cvar:lower(), read(entry.cvar)) end
	end
end

local function step()
	if ns.InCombat() or P.loading then return end
	local nextStep = queue[1]
	if not nextStep then
		if G.level == "own" and G.own and not G.fineDone then
			G.fineDone = true
			queueFine()
			if queue[1] then return end
		end
		finish()
		return
	end
	local rested = standing()
	-- Raising detail triggers loading; wait until the player stands still.
	if nextStep.value > (read(nextStep.cvar) or 0) and rested < STILL then return end
	if screenOnly[nextStep.cvar] and rested < STILL_LONG then return end
	table.remove(queue, 1)
	write(nextStep)
end

local function flush()
	for _, entry in ipairs(queue) do write(entry) end
	wipe(queue)
	if G.level == "own" and G.own then
		queueFine()
		for _, entry in ipairs(queue) do write(entry) end
		wipe(queue)
	end
	finish()
end

-- atOnce: behind a loading screen or on a button press.
function G.Go(level, atOnce)
	-- With a rival active only restoring is allowed.
	if G.rival and level ~= "own" then return end
	if level == "own" and not G.own then
		G.level = "own"
		wipe(queue)
		return
	end
	G.own = G.own or snapshot()
	local changed = level ~= G.level
	G.level = level
	G.fineDone = false
	wipe(queue)
	local want = wanted(level)
	for _, entry in ipairs(order) do
		local value = want[entry.cvar]
		if value and read(entry.cvar) ~= value then
			queue[#queue + 1] = { cvar = entry.cvar, value = value }
		end
	end
	if changed then ns.Say("MARK", level) end
	if atOnce and not ns.InCombat() then
		flush()
	elseif not ticker then
		ticker = C_Timer.NewTicker(STEP, step)
	end
	ns.Say("GRAPHICS")
end

function G.Settled()
	return #queue == 0 and GetTime() - (G.wroteAt or -99) > 5
end

function G.Update(atOnce)
	if G.trial then return end
	G.Go(G.LevelFor(P.kind, P.key), atOnce)
end

----------------------------------------------------------------------------------------------------
-- User choices
----------------------------------------------------------------------------------------------------

function G.SetMode(kind, mode)
	G.rival = nil
	ns.db.mode[kind] = mode
	if mode == "custom" and not ns.db.custom[kind] then ns.db.custom[kind] = {} end
	ns.Auto.Refresh()
	G.Update(mode ~= "auto" and G.ModeKind(P.kind, P.key) == kind)
	ns.Say("GRAPHICS")
end

function G.SetPlaceMode(key, mode)
	G.rival = nil
	ns.db.learned[key] = ns.db.learned[key] or { kind = P.kind, name = P.name }
	ns.db.learned[key].mode = mode
	ns.Auto.Refresh()
	G.Update(mode ~= nil and mode ~= "auto" and key == P.key)
	ns.Say("GRAPHICS")
end

function G.SetAll(mode)
	for _, kind in ipairs(P.KINDS) do ns.db.mode[kind] = mode end
	if mode == "own" then
		for _, learned in pairs(ns.db.learned) do learned.mode = nil end
	end
	G.rival = nil
	ns.Auto.Refresh()
	G.Update(mode == "own")
	ns.Say("GRAPHICS")
end

G.PRESETS = {
	{ id = "looks", mode = { world = "own", city = "own", dungeon = "own", raid = "half", pvp = "half" } },
	{ id = "balance", mode = { world = "own", city = "half", dungeon = "half", raid = "light", pvp = "light" } },
	{ id = "frames", mode = { world = "light", city = "light", dungeon = "light", raid = "light", pvp = "light" } },
}

function G.ApplyPreset(preset)
	for kind, mode in pairs(preset.mode) do ns.db.mode[kind] = mode end
	G.rival = nil
	ns.Auto.Refresh()
	G.Update(true)
	ns.Say("GRAPHICS")
end

function G.IsPreset(preset)
	for kind, mode in pairs(preset.mode) do
		if ns.db.mode[kind] ~= mode then return false end
	end
	return true
end

function G.SetCustom(kind, id, value)
	G.rival = nil
	ns.db.custom[kind] = ns.db.custom[kind] or {}
	ns.db.custom[kind][id] = value
	if ns.db.mode[kind] == "custom" and G.ModeKind(P.kind, P.key) == kind then G.Update(true) end
	ns.Say("GRAPHICS")
end

-- External CVar changes
ns.Listen("CVAR", function(cvar, value, owner)
	if not ns.db then return end
	if owner == ns.GAME and (cvar == "graphicsquality" or cvar == "raidgraphicsquality") then
		chooseQuality(cvar == "raidgraphicsquality")
		return
	end
	local name = managed[cvar]
	-- Driven CVars also change on their own (owner == nil); those are ignored.
	if name or owner then G.NoteOwn(cvar, value) end
	if not name or not tonumber(value) then return end
	if owner and owner ~= ns.GAME then
		-- Two addons managing the same CVars would fight forever. Restore ours and back off.
		if G.Active() and G.rival ~= owner then
			G.rival = owner
			if G.trial then ns.Auto.StopTrial() else G.Update() end
			ns.Say("GRAPHICS")
		end
		return
	end
	if not G.own then return end
	-- Changed by hand while lowered: stop managing this setting here.
	if G.level ~= "own" and G.level ~= "custom" then ns.Auto.KeepMine(name:gsub("^raidGraphics", ""):gsub("^graphics", "")) end
end)

----------------------------------------------------------------------------------------------------
-- Enter, leave, log out
----------------------------------------------------------------------------------------------------

-- After a crash the lowered values are still in place; lastOwn has the originals from the last clean logout. A
-- user who lowered the settings with the addon disabled leaves the same trace, so ask. If a value matches neither,
-- it was the user's choice.
local function lookForLost()
	local last = ns.db.lastOwn
	if not last or G.own then return end
	local differs = 0
	for _, entry in ipairs(order) do
		local was, is = last[entry.cvar], read(entry.cvar)
		if was and is and was ~= is then
			local ours = is == G.ValueFor(entry, "half", was) or is == G.ValueFor(entry, "light", was)
			for _, custom in pairs(ns.db.custom) do ours = ours or custom[entry.setting.id] == is end
			-- Not answered last session: ask again regardless.
			if not ours and not ns.db.lostOpen then return end
			differs = differs + 1
		end
	end
	ns.db.lostOpen = nil
	if differs == 0 then return end
	G.lost = last
	ns.Say("LOOK_LOST")
end

function G.AnswerLost(putBack)
	local last = G.lost
	G.lost = nil
	if not last or not putBack then return end
	G.own = last
	G.level = "light"
	G.Go("own", true)
	G.Update()
end

local first = true
ns.Listen("PLACE", function(behindScreen)
	if first then
		first = false
		lookForLost()
	end
	if behindScreen and G.IsOpen(P.kind) then
		-- Outdoors only the settings without a hitch are lowered, after arrival. Restore the rest while the
		-- loading screen is up.
		if not G.trial then G.Go("own", true) end
	else
		G.Update(behindScreen)
	end
end)

local afterArrival
ns.On("LOADING_SCREEN_DISABLED", function()
	if afterArrival then afterArrival:Cancel() end
	afterArrival = C_Timer.NewTimer(3, function() G.Update() end)
end)

-- Log out with the user's values, for the character screen and in case the addon gets disabled.
ns.On("PLAYER_LOGOUT", function()
	G.trial = nil
	local own, refused = G.own, false
	if own then
		wipe(queue)
		for _, entry in ipairs(order) do
			local mine = G.own[entry.cvar]
			if mine and read(entry.cvar) ~= mine then ns.WriteCVar(entry.cvar, mine) end
		end
		for name, mine in pairs(G.own) do
			if read(name) ~= mine then ns.WriteCVar(name, mine) end
			refused = refused or read(name) ~= mine
		end
		G.own = nil
	end
	ns.db.lostOpen = G.lost and true or nil
	ns.db.lastOwn = G.lost or (refused or G.Active()) and snapshot() or nil
	-- Values that could not be written back stay in lastOwn.
	if ns.db.lastOwn and not G.lost then
		for name, mine in pairs(own or {}) do ns.db.lastOwn[name] = mine end
	end
end)
