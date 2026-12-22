local folder, ns = ...
local O = ns.Owner
local Call = ns.Call

-- Installed addons: enabled state, CPU cost, saved sets. "Foo_Bar" folders are grouped under "Foo" if it is
-- installed.
local A = { families = {}, byName = {} }
ns.Addons = A

-- The addon search toggles addons on every reload; keep it to the current character.
local function forAll()
	return ns.db.allCharacters and not ns.char.hunt
end

function ns.Character()
	if forAll() then return nil end
	return UnitGUID("player")
end

local function isOn(name)
	return (Call(C_AddOns.GetAddOnEnableState, name, ns.Character()) or 0) > 0
end
A.IsOn = isOn

function A.Build()
	wipe(A.families)
	wipe(A.byName)
	local names = {}
	local count = C_AddOns.GetNumAddOns()
	for i = 1, count do
		local name = C_AddOns.GetAddOnInfo(i)
		names[name] = true
	end
	for i = 1, count do
		local name, _, notes = C_AddOns.GetAddOnInfo(i)
		local root = name
		local prefix = name:match("^(.-)_")
		if prefix and prefix ~= "" and names[prefix] then root = prefix end
		local family = A.byName[root]
		if not family then
			family = { name = root, members = {} }
			A.byName[root] = family
			A.families[#A.families + 1] = family
		end
		family.members[#family.members + 1] = name
		A.byName[name] = family
		if name == root then
			family.notes = O.Strip(notes)
			family.title = O.Title(name)
			family.version = O.Strip(Call(C_AddOns.GetAddOnMetadata, name, "Version"))
		end
	end
	table.sort(A.families, function(a, b) return a.title:lower() < b.title:lower() end)
end

function A.Family(name)
	if #A.families == 0 then A.Build() end
	return A.byName[name]
end

function A.List()
	if #A.families == 0 then A.Build() end
	return A.families
end

----------------------------------------------------------------------------------------------------
-- CPU cost in ms per frame, from C_AddOnProfiler
----------------------------------------------------------------------------------------------------

local METRIC = Enum and Enum.AddOnProfilerMetric or {}
local LIVE, SESSION, SPIKES = METRIC.RecentAverageTime or 1, METRIC.SessionAverageTime or 0, METRIC.CountTimeOver50Ms or 8

function A.CanMeasure()
	return C_AddOnProfiler ~= nil and Call(C_AddOnProfiler.IsEnabled) == true
end

local function metric(name, which)
	return A.CanMeasure() and Call(C_AddOnProfiler.GetAddOnMetric, name, which) or 0
end

function A.Cost(family, live)
	local total = 0
	for _, name in ipairs(family.members) do total = total + metric(name, live and LIVE or SESSION) end
	return total
end

-- Number of frames over 50 ms.
function A.Hitches(family)
	local total = 0
	for _, name in ipairs(family.members) do total = total + metric(name, SPIKES) end
	return total
end

function A.TotalCost(live)
	return A.CanMeasure() and Call(C_AddOnProfiler.GetOverallMetric, live and LIVE or SESSION) or 0
end

function A.FrameTime()
	local fps = Call(GetFramerate) or 0
	return fps > 0 and 1000 / fps or 0
end

-- By cost, descending.
function A.Top(n)
	local list = {}
	for _, family in ipairs(A.List()) do
		local cost = A.Cost(family)
		if cost > 0.005 then list[#list + 1] = { family = family, cost = cost } end
	end
	table.sort(list, function(a, b) return a.cost > b.cost end)
	for i = #list, n + 1, -1 do list[i] = nil end
	return list
end

----------------------------------------------------------------------------------------------------
-- Enable state
----------------------------------------------------------------------------------------------------

-- State at login, for this character and for all of them.
local startMine, startAll = {}, {}

local function remember()
	local me = UnitGUID("player")
	for i = 1, C_AddOns.GetNumAddOns() do
		local name = C_AddOns.GetAddOnInfo(i)
		startMine[name] = (Call(C_AddOns.GetAddOnEnableState, name, me) or 0) > 0
		startAll[name] = (Call(C_AddOns.GetAddOnEnableState, name, nil) or 0) > 0
	end
end

local function atStart()
	return forAll() and startAll or startMine
end

local function write(name, on)
	if name == folder then return end
	Call(on and C_AddOns.EnableAddOn or C_AddOns.DisableAddOn, name, ns.Character())
end

local function needs(name, seen)
	-- pcall-style: ok first. Dependencies may name addons that are not installed.
	local list = { pcall(C_AddOns.GetAddOnDependencies, name) }
	for i = 2, list[1] and #list or 1 do
		local dep = list[i]
		if not seen[dep] then
			seen[dep] = true
			needs(dep, seen)
		end
	end
	return seen
end
A.Needs = needs

function A.Set(family, on)
	-- Do not enable parts the user had disabled.
	local parts = ns.char.parts or {}
	ns.char.parts = parts
	if on then
		local only = parts[family.name]
		for _, name in ipairs(family.members) do
			if not only or only[name] then
				write(name, true)
				for dep in pairs(needs(name, {})) do write(dep, true) end
			end
		end
		parts[family.name] = nil
	else
		local were = {}
		for _, name in ipairs(family.members) do
			if isOn(name) then were[name] = true end
			write(name, false)
		end
		if next(were) then parts[family.name] = were end
	end
	ns.Say("ADDONS")
end

-- Enabled addons that depend on this one.
function A.NeededBy(family)
	local list, seen = {}, {}
	for _, other in ipairs(A.List()) do
		if other ~= family then
			for _, name in ipairs(other.members) do
				for dep in pairs(needs(name, {})) do
					if A.byName[dep] == family and isOn(name) and not seen[other] then
						seen[other] = true
						list[#list + 1] = other.title
					end
				end
			end
		end
	end
	return list
end

function A.Changed(family)
	local start = atStart()
	for _, name in ipairs(family.members) do
		if start[name] ~= nil and start[name] ~= isOn(name) then return true end
	end
	return false
end

function A.CountChanged()
	local n = 0
	for _, family in ipairs(A.List()) do
		if A.Changed(family) then n = n + 1 end
	end
	return n
end

function A.Undo()
	-- ResetAddOns also restores the per-character states.
	Call(C_AddOns.ResetAddOns)
	for name, on in pairs(atStart()) do
		if isOn(name) ~= on then write(name, on) end
	end
	ns.Say("ADDONS")
end

function A.SetScope(all)
	ns.db.allCharacters = all
	ns.Say("ADDONS")
end

----------------------------------------------------------------------------------------------------
-- Sets
----------------------------------------------------------------------------------------------------

function A.Enabled()
	local on = {}
	for i = 1, C_AddOns.GetNumAddOns() do
		local name = C_AddOns.GetAddOnInfo(i)
		if isOn(name) then on[name] = true end
	end
	return on
end

function A.Apply(on)
	for i = 1, C_AddOns.GetNumAddOns() do
		local name = C_AddOns.GetAddOnInfo(i)
		if isOn(name) ~= (on[name] == true) then write(name, on[name] == true) end
	end
	ns.Say("ADDONS")
end

function A.SaveSet(name)
	for _, set in ipairs(ns.db.sets) do
		if set.name == name then
			set.on = A.Enabled()
			return
		end
	end
	table.insert(ns.db.sets, { name = name, on = A.Enabled() })
end

function A.DeleteSet(name)
	for i, set in ipairs(ns.db.sets) do
		if set.name == name then
			table.remove(ns.db.sets, i)
			return
		end
	end
end

ns.On("PLAYER_LOGIN", remember)
