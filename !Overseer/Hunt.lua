local folder, ns = ...
local A = ns.Addons

-- Bisects the enabled addons: keep half of the suspects, reload, ask. 60 addons take six rounds. The original
-- selection is restored at the end.
local H = {}
ns.Hunt = H

function H.State()
	return ns.char.hunt
end

-- Cleared addons stay enabled; the bug may depend on them.
local function applyStep(hunt)
	local on = { [folder] = true }
	local resting = {}
	for _, root in ipairs(hunt.resting) do resting[root] = true end
	local function add(root)
		local family = A.Family(root)
		if not family then return end
		for _, name in ipairs(family.members) do
			local needs, waits = A.Needs(name, {}), not hunt.before[name]
			for dep in pairs(needs) do
				local other = A.Family(dep)
				waits = waits or other ~= nil and other ~= family and resting[other.name] == true
			end
			-- Its dependency is resting in this round, so enabling it would enable a resting suspect.
			if not waits then
				on[name] = true
				for dep in pairs(needs) do
					if hunt.before[dep] then on[dep] = true end
				end
			end
		end
	end
	for _, root in ipairs(hunt.cleared) do add(root) end
	for _, root in ipairs(hunt.testing) do add(root) end
	A.Apply(on)
end

local function split(hunt)
	local half = math.ceil(#hunt.suspects / 2)
	hunt.testing, hunt.resting = {}, {}
	for i, root in ipairs(hunt.suspects) do
		table.insert(i <= half and hunt.testing or hunt.resting, root)
	end
	hunt.step = hunt.step + 1
	applyStep(hunt)
end

function H.StepsLeft(count)
	local steps = 0
	while count > 1 do
		count = math.ceil(count / 2)
		steps = steps + 1
	end
	return steps
end

local function allSuspects()
	local list = {}
	for _, family in ipairs(A.List()) do
		if family.name ~= folder and A.IsOn(family.name) then list[#list + 1] = family.name end
	end
	return list
end

function H.CountSuspects()
	return #allSuspects()
end

function H.Start()
	-- Must be set first: scope checks read it.
	ns.char.hunt = {}
	local suspects = allSuspects()
	-- Dependencies first. Each tested half is then self-contained, and an addon enabled only as a dependency is
	-- never cleared by mistake.
	local isSuspect, placed, sorted = {}, {}, {}
	for _, root in ipairs(suspects) do isSuspect[root] = true end
	local function place(root)
		if placed[root] or not isSuspect[root] then return end
		placed[root] = true
		for _, name in ipairs(A.Family(root).members) do
			for dep in pairs(A.Needs(name, {})) do
				local family = A.Family(dep)
				if family then place(family.name) end
			end
		end
		sorted[#sorted + 1] = root
	end
	for _, root in ipairs(suspects) do place(root) end
	suspects = sorted
	if #suspects < 2 then
		ns.char.hunt = nil
		return false
	end
	local hunt = { before = A.Enabled(), suspects = suspects, cleared = {}, step = 0, total = H.StepsLeft(#suspects) }
	ns.char.hunt = hunt
	split(hunt)
	return true
end

-- Returns true if another reload is needed.
function H.Answer(stillThere)
	local hunt = ns.char.hunt
	if not hunt or hunt.found then return false end
	local guilty = stillThere and hunt.testing or hunt.resting
	for _, root in ipairs(stillThere and hunt.resting or hunt.testing) do table.insert(hunt.cleared, root) end
	hunt.suspects = guilty
	if #hunt.suspects == 1 then
		hunt.found = hunt.suspects[1]
		A.Apply(hunt.before)
		return false
	end
	split(hunt)
	return true
end

function H.Stop()
	local hunt = ns.char.hunt
	if not hunt then return end
	A.Apply(hunt.before)
	ns.char.hunt = nil
end

function H.Finish(turnOff)
	local hunt = ns.char.hunt
	if not hunt then return end
	A.Apply(hunt.before)
	local family = turnOff and A.Family(hunt.found)
	if family then A.Set(family, false) end
	ns.char.hunt = nil
end
