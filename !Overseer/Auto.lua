local _, ns = ...
local P, G = ns.Places, ns.Graphics
local Call = ns.Call

-- Auto mode. Samples FPS with the user's settings, tries a lower level if it misses the goal, and keeps that level
-- only if it is a measurable win.
local U = {}
ns.Auto = U

local ENOUGH = 0.95     -- share of the goal that counts as reached
local SLIPPED = 0.85    -- hysteresis: a place that was fine is re-evaluated below this
local WORTH = 0.10      -- minimum gain that justifies a lower level
local VISIT = 40        -- seconds of samples before a decision
local MEMORY = 90       -- averaging window, seconds
local ARRIVAL = 10      -- seconds ignored after a loading screen
local LEVELS = { "own", "half", "light" }

local visit = { changes = 0 }

-- Foreground FPS cap from the game options, 0 if off.
local function frameLimit()
	return Call(C_CVar.GetCVar, "useMaxFPS") == "1" and tonumber((Call(C_CVar.GetCVar, "maxFPS"))) or 0
end

-- FPS above the cap cannot be measured, so the cap limits the goal.
function U.Goal()
	local limit = frameLimit()
	return limit > 0 and math.min(ns.db.goal, limit) or ns.db.goal
end

-- Samples are only comparable under the same settings and FPS cap.
local function signature()
	local parts = { frameLimit() }
	for _, setting in ipairs(G.SETTINGS) do parts[#parts + 1] = tostring(G.Own("graphics" .. setting.id)) end
	return table.concat(parts, ",")
end

local function record(create)
	local key = P.key
	local learned = ns.db.learned[key]
	if not learned and create then
		learned = { kind = P.kind }
		ns.db.learned[key] = learned
	end
	if learned then
		if P.key ~= "world" then learned.name = P.name or learned.name end
		local sign = signature()
		-- Until LOOK_LOST is answered the current values may not be the user's own.
		if learned.sign ~= sign and not G.lost then
			learned.sign = sign
			learned.own, learned.half, learned.light, learned.pick, learned.why = nil, nil, nil, nil, nil
			visit = { changes = 0 }
		end
	end
	return learned
end

function U.Decide(learned, goal)
	local own, half, light = learned.own, learned.half, learned.light
	if not own then return "own", nil end
	local target = goal * (learned.why == "enough" and SLIPPED or ENOUGH)
	if own.fps >= target then return "own", "enough" end
	if not half then return "half", "trying" end
	local halfGain = half.fps / own.fps - 1
	if half.fps >= goal * ENOUGH and halfGain >= WORTH / 2 then return "half", "helps" end
	if not light then return "light", "trying" end
	local lightGain = light.fps / own.fps - 1
	-- Goal missed either way: "light" has to beat "half" by a clear margin.
	local margin = light.fps >= goal * ENOUGH and 0.03 or WORTH
	if halfGain >= WORTH and halfGain >= lightGain - margin then return "half", "helps" end
	if lightGain >= WORTH then return "light", "helps" end
	return "own", "useless"
end

function U.IsEnough(fps)
	return fps >= U.Goal() * ENOUGH
end

-- Highest average of a judged place if even that misses the goal, otherwise nil.
function U.Short(learned)
	if not learned or learned.why ~= "helps" and learned.why ~= "useless" then return nil end
	local best = 0
	for _, level in ipairs(LEVELS) do best = math.max(best, learned[level] and learned[level].fps or 0) end
	return best > 0 and not U.IsEnough(best) and best or nil
end

-- Highest average seen anywhere, nil without data.
function U.Best()
	local best
	for _, learned in pairs(ns.db.learned) do
		for _, level in ipairs(LEVELS) do
			local seen = learned[level]
			if seen and seen.n >= VISIT / 2 then best = math.max(best or 0, seen.fps) end
		end
	end
	return best
end

-- Default for a new place: the most common result for its kind.
local function usual(kind)
	local votes, best = {}, "own"
	for _, learned in pairs(ns.db.learned) do
		if learned.kind == kind and learned.pick and learned.why ~= "trying" then
			votes[learned.pick] = (votes[learned.pick] or 0) + 1
			if votes[learned.pick] > (votes[best] or 0) then best = learned.pick end
		end
	end
	return best
end

function U.Pick(kind, key)
	local learned = ns.db.learned[key]
	if kind == "town" and not (learned and learned.busy) then
		learned = ns.db.learned.world
	end
	if learned and learned.pick then return learned.pick end
	return G.IsOpen(kind) and "own" or usual(kind)
end

function U.KeepMine(id)
	local learned = record(true)
	learned.mine = learned.mine or {}
	learned.mine[id] = true
end

----------------------------------------------------------------------------------------------------
-- Input check: is anybody at the keyboard
----------------------------------------------------------------------------------------------------

local cursorX, cursorY, activeAt = 0, 0, -99

-- A minimized client runs at the background cap. Near that cap only cursor movement proves that the game is in
-- front.
local function isPlaying(fps)
	local x, y = Call(GetCursorPosition)
	if x and (x ~= cursorX or y ~= cursorY) then
		cursorX, cursorY, activeAt = x, y, GetTime()
	end
	local idle = GetTime() - activeAt
	if Call(C_CVar.GetCVar, "useMaxFPSBk") == "1" then
		local cap = tonumber((Call(C_CVar.GetCVar, "maxFPSBk"))) or 0
		if fps <= cap + 3 then return idle < 1.5 end
	end
	return idle < 20 or Call(IsPlayerMoving) == true
end

-- Detects a client that was minimized while counting: idle seconds at the background cap, combined with faster
-- ones or with no input at all. Not usable if the game was already that slow at the start.
local function watchForLeaving(fpsAtStart)
	local cap = Call(C_CVar.GetCVar, "useMaxFPSBk") == "1" and tonumber((Call(C_CVar.GetCVar, "maxFPSBk"))) or nil
	if cap and fpsAtStart <= cap + 5 then cap = nil end
	local slow, fast, touched = false, false, false
	isPlaying(0)
	local since = GetTime()
	local ticker = cap and C_Timer.NewTicker(1, function()
		isPlaying(0)
		local here = activeAt > since or Call(IsPlayerMoving) == true
		local fps = Call(GetFramerate) or 0
		since = GetTime()
		touched = touched or here
		slow = slow or not here and math.abs(fps - cap) <= 2
		fast = fast or fps > cap * 1.3
	end)
	return function()
		if ticker then ticker:Cancel() end
		return slow and (fast or not touched)
	end
end

local function average(slot, fps)
	slot = slot or { fps = 0, n = 0 }
	slot.n = math.min(slot.n + 1, MEMORY)
	slot.fps = slot.fps + (fps - slot.fps) / slot.n
	return slot
end

local function judge(learned)
	-- Prefer samples from the same visit: population and time of day are comparable.
	local seen = {}
	for _, level in ipairs(LEVELS) do
		seen[level] = visit[level] and visit[level].n >= VISIT / 2 and visit[level] or learned[level]
	end
	seen.why = learned.why
	local pick, why = U.Decide(seen, U.Goal())
	local changed = pick ~= learned.pick
	learned.pick, learned.why = pick, why
	if changed then ns.Say("GRAPHICS") end
	-- At most two downgrades per visit; going back up is always allowed.
	if pick ~= G.level and G.IsOpen(P.kind) and (pick == "own" or visit.changes < 2) then
		visit.changes = visit.changes + 1
		G.Update()
	end
end

local function sample()
	if P.loading or G.trial or G.rival or G.lost or not G.Settled() then return end
	if GetTime() - (P.arrived or 0) < ARRIVAL then return end
	if G.Mode(P.kind, P.key) ~= "auto" then return end
	local fps = Call(GetFramerate)
	if not fps or fps <= 0 or not isPlaying(fps) then return end
	local level = G.level
	if level == "custom" then return end
	local learned = record(true)
	learned[level] = average(learned[level], fps)
	visit[level] = average(visit[level], fps)
	if P.kind == "town" then
		-- A resting area uses the open world result unless it is clearly slower.
		local world = ns.db.learned.world
		local usualFps = world and world.own and world.own.fps or U.Goal()
		if level == "own" and visit[level].n >= VISIT then
			local busy = learned.own.fps < usualFps * 0.75 and learned.own.fps < U.Goal() * ENOUGH
			if busy ~= (learned.busy or false) then learned.busy = busy or nil end
		end
		if not learned.busy then return end
	end
	if visit[level].n >= VISIT and visit[level].n % 10 == 0 then judge(learned) end
end
U.Sample = sample

local ticker
function U.Refresh()
	local needed = false
	for _, mode in pairs(ns.db.mode) do needed = needed or mode == "auto" end
	for _, learned in pairs(ns.db.learned) do needed = needed or learned.mode == "auto" end
	if needed and not ticker then
		ticker = C_Timer.NewTicker(1, sample)
	elseif not needed and ticker then
		ticker:Cancel()
		ticker = nil
	end
end

function U.IsOn()
	return ticker ~= nil
end

function U.SetGoal(goal)
	ns.db.goal = goal
	-- Samples do not depend on the goal, only the decision does.
	for _, learned in pairs(ns.db.learned) do
		if learned.why then
			learned.why = nil
			learned.pick, learned.why = U.Decide(learned, U.Goal())
		end
	end
	visit = { changes = 0 }
	G.Update()
	ns.Say("GRAPHICS")
end

function U.Forget(key)
	ns.db.learned[key] = nil
	if key == P.key then
		visit = { changes = 0 }
		G.Update()
	end
	ns.Say("GRAPHICS")
end

----------------------------------------------------------------------------------------------------
-- Manual test: own, light, own again
----------------------------------------------------------------------------------------------------

local SETTLE, COUNT = 1.5, 5
local counter = CreateFrame("Frame")
counter:Hide()
counter:SetScript("OnUpdate", function(self, elapsed)
	self.frames = self.frames + 1
	self.seconds = self.seconds + elapsed
end)

function U.TrialSeconds()
	return 3 * (SETTLE + COUNT)
end

local function endTrial(result)
	local trial = G.trial
	if not trial then return end
	G.trial = nil
	counter:Hide()
	U.last = result
	G.Update(result ~= nil)
	ns.Say("TRIAL", result)
end

function U.StopTrial()
	endTrial(nil)
end

local function phase(trial, index)
	if G.trial ~= trial then return end
	if index > 3 then
		local own = (trial[1] + trial[3]) / 2
		local result = { key = P.key, name = P.name, open = G.IsOpen(P.kind), own = own, light = trial[2], gain = trial[2] / own - 1 }
		local cap = frameLimit()
		result.capped = cap > 0 and own >= cap * 0.97
		result.addons = ns.Addons.TotalCost(true)
		local learned = record(true)
		learned.own = { fps = own, n = 60 }
		learned.light = { fps = trial[2], n = 60 }
		-- "half" is not part of the test; interpolate.
		learned.half = learned.half or { fps = own + (trial[2] - own) / 2, n = 1 }
		learned.pick, learned.why = U.Decide(learned, U.Goal())
		endTrial(result)
		return
	end
	G.Go(index == 2 and "light" or "own", true)
	C_Timer.After(SETTLE, function()
		if G.trial ~= trial then return end
		counter.frames, counter.seconds = 0, 0
		counter:Show()
		local wasAway = watchForLeaving(trial.fps)
		C_Timer.After(COUNT, function()
			local away = wasAway()
			if G.trial ~= trial then return end
			counter:Hide()
			trial[index] = counter.seconds > 0 and counter.frames / counter.seconds or 1
			if away then
				endTrial({ key = P.key, name = P.name, away = true, capped = true, own = 0, light = 0, gain = 0, addons = 0 })
				return
			end
			phase(trial, index + 1)
		end)
	end)
end

function U.StartTrial()
	if G.trial or ns.InCombat() or P.loading or G.rival then return false end
	if G.lost then
		ns.Say("LOOK_LOST")
		return false
	end
	G.trial = { startedAt = GetTime(), fps = Call(GetFramerate) or 0 }
	ns.Say("TRIAL_START")
	phase(G.trial, 1)
	return true
end

ns.On("PLAYER_REGEN_DISABLED", U.StopTrial)
ns.Listen("LEAVING", U.StopTrial)
ns.Listen("PLACE", function() visit = { changes = 0 } end)
ns.Listen("READY", U.Refresh)
