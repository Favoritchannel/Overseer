local _, ns = ...
local O = ns.Owner
local Read, Call = ns.Read, ns.Call

-- Collects minimap buttons into one menu. The original buttons are reparented, so their scripts and tooltips keep
-- working.
local C = { list = {}, byFrame = {} }
ns.Collector = C

-- Map pins are buttons as well and there can be hundreds of them.
local PIN = { "pin", "node", "note", "poi", "icon%d", "marker", "waypoint", "blip" }

local function looksLikePin(name)
	name = name:lower()
	for _, word in ipairs(PIN) do
		if name:find(word) then return true end
	end
	-- Pins are usually numbered, minimap buttons are not.
	return name:find("%d$") ~= nil and not name:find("button")
end

local function isButton(frame)
	local name = Read(frame, "GetName")
	if type(name) ~= "string" or name:find("^Overseer") then return false end
	if name:find("^LibDBIcon10_") then return true end
	if looksLikePin(name) and not name:lower():find("minimap") then return false end
	if not Read(frame, "IsObjectType", "Button") then return false end
	local w, h = Read(frame, "GetSize")
	if not w or w < 16 or w > 52 or not h or h < 16 or h > 52 then return false end
	if not (Read(frame, "GetScript", "OnClick") or Read(frame, "GetScript", "OnMouseUp") or Read(frame, "GetScript", "OnMouseDown")) then return false end
	local owner = O.OfFrame(frame)
	return owner ~= nil and owner ~= ns.GAME
end

local function describe(frame)
	local name = Read(frame, "GetName")
	local data = name:match("^LibDBIcon10_(.+)$")
	local owner = data and O.Match(data)
	if not owner then
		local found, guess = O.OfFrame(frame)
		if found and found ~= ns.GAME and not guess then owner = found end
	end
	local title = owner and O.Title(owner) or data or name
	return { frame = frame, name = name, owner = owner, title = title }
end

local PLACES = { "Minimap", "MinimapBackdrop", "MinimapCluster" }

-- Buttons already held by another collector are left alone.
function C.Scan()
	local fresh = false
	C.taken = nil
	local function consider(frame)
		if C.byFrame[frame] or Read(frame, "IsForbidden") or Read(frame, "IsProtected") or not isButton(frame) then return end
		local entry = describe(frame)
		C.byFrame[frame] = entry
		C.list[#C.list + 1] = entry
		fresh = true
	end
	for _, place in ipairs(PLACES) do
		local parent = _G[place]
		if parent then
			for _, child in ipairs({ parent:GetChildren() }) do consider(child) end
		end
	end
	local lib = LibStub and LibStub("LibDBIcon-1.0", true)
	if lib and type(lib.objects) == "table" then
		for _, frame in pairs(lib.objects) do
			local parent = Read(frame, "GetParent")
			local holder = parent and parent ~= C.shelf and O.OfFrame(parent)
			if holder and holder ~= ns.GAME and not C.byFrame[frame] then
				C.taken = holder
			else
				consider(frame)
			end
		end
	end
	if fresh then
		table.sort(C.list, function(a, b) return a.title:lower() < b.title:lower() end)
	end
	return fresh
end

-- Menu entries are either button entries or addon families without a button.
local function keyOf(item)
	return item.frame and item.name or "+" .. item.name
end

local function favorite(item)
	local key = keyOf(item)
	for i, name in ipairs(ns.db.buttons.favorites) do
		if name == key then return i end
	end
end

-- "drawer", "front" (favorite), "map" (stays on the minimap) or "hidden".
function C.State(entry)
	return ns.db.buttons.state[entry.name] or favorite(entry) and "front" or "drawer"
end

-- With both of our buttons hidden the menu could not be opened.
function C.IsOn()
	return ns.db.buttons.gather and (ns.db.map.shown or ns.db.bag.shown)
end

local function wantsShelf(entry)
	return C.IsOn() and C.State(entry) ~= "map"
end

----------------------------------------------------------------------------------------------------
-- Reparenting
----------------------------------------------------------------------------------------------------

C.shelf = CreateFrame("Frame", nil, UIParent)
C.shelf:Hide()

local moving = false
local INSISTS = 4

local release

-- "moving" tells our own calls from the addon's in the hooks. Third-party frames may error at any step, hence the
-- pcall.
local function try(move, ...)
	moving = true
	local ok = pcall(move, ...)
	moving = false
	return ok
end

local function giveUp(entry)
	release(entry)
	entry.lost = true
	C_Timer.After(0, function() ns.Say("BUTTONS") end)
end

local function shelve(entry) entry.frame:SetParent(C.shelf) end

local function pointsOf(frame, except)
	local points = {}
	for i = 1, frame:GetNumPoints() do
		local point = { frame:GetPoint(i) }
		if not except or point[2] ~= except then points[#points + 1] = point end
	end
	return points
end

-- Addons re-anchor their buttons on refresh. Take it back INSISTS times, then leave it on the minimap.
local function onMoved(frame)
	local entry = C.byFrame[frame]
	if moving or not entry or not entry.held then return end
	-- Repositioned by its addon while held: remember the new anchor for the way back.
	local ok, points = pcall(pointsOf, frame, entry.cell)
	if ok and points[1] then
		entry.home.points = points
		-- An anchor without a relative frame resolves to the current parent, here the shelf.
		for _, point in ipairs(points) do
			if point[2] == C.shelf then point[2] = entry.home.parent end
		end
	end
	if entry.queued then return end
	entry.queued = true
	C_Timer.After(0.2, function()
		entry.queued = nil
		if not entry.held then return end
		if Read(frame, "GetParent") == entry.home.parent then
			entry.returns = (entry.returns or 0) + 1
			if entry.returns > INSISTS then return giveUp(entry) end
			try(shelve, entry)
		end
		ns.Say("BUTTONS")
	end)
end

-- LibDBIcon fixes strata and level; SetFrameStrata is ignored until that is undone.
local function unpin(entry)
	local frame = entry.frame
	if Read(frame, "HasFixedFrameStrata") then
		entry.strataPinned = true
		frame:SetFixedFrameStrata(false)
	end
	if Read(frame, "HasFixedFrameLevel") then
		entry.levelPinned = true
		frame:SetFixedFrameLevel(false)
	end
end

local function pin(entry)
	local frame = entry.frame
	if entry.strataPinned then frame:SetFixedFrameStrata(true) end
	if entry.levelPinned then frame:SetFixedFrameLevel(true) end
	entry.strataPinned, entry.levelPinned = nil, nil
end

-- LibDBIcon "show on mouseover" would fade the button out inside the menu.
local function stayVisible(entry)
	local frame = entry.frame
	if frame.showOnMouseover and frame.fadeOut then
		entry.fades, frame.showOnMouseover = true, false
		frame.fadeOut:Stop()
	end
	frame:SetAlpha(1)
end

-- Dragging inside the menu sorts, so the button's own drag scripts are swapped out.
local function drop() ns.Drawer.Drop() end

local function grip(entry)
	local frame = entry.frame
	if Read(frame, "GetScript", "OnDragStop") == drop then return end
	entry.dragStart, entry.dragStop = Read(frame, "GetScript", "OnDragStart"), Read(frame, "GetScript", "OnDragStop")
	frame:SetScript("OnDragStart", function() ns.Drawer.Lift(entry, frame) end)
	frame:SetScript("OnDragStop", drop)
	frame:RegisterForDrag("LeftButton")
end

local function letGo(entry)
	local frame = entry.frame
	if Read(frame, "GetScript", "OnDragStop") ~= drop then return end
	frame:SetScript("OnDragStart", entry.dragStart)
	frame:SetScript("OnDragStop", entry.dragStop)
end

local function take(entry)
	local frame = entry.frame
	entry.home = {
		parent = frame:GetParent(), strata = frame:GetFrameStrata(), level = frame:GetFrameLevel(), scale = frame:GetScale(),
		alpha = frame:GetAlpha(), points = pointsOf(frame),
	}
	entry.held = true
	if not entry.hooked then
		entry.hooked = true
		hooksecurefunc(frame, "SetPoint", onMoved)
		hooksecurefunc(frame, "SetParent", onMoved)
	end
	stayVisible(entry)
	unpin(entry)
	shelve(entry)
	grip(entry)
end

local function hold(entry)
	if not entry.held and not entry.lost and not try(take, entry) then giveUp(entry) end
end

local function putBack(entry)
	local frame, home = entry.frame, entry.home
	frame:SetParent(home.parent)
	frame:SetFrameStrata(home.strata)
	frame:SetFrameLevel(home.level)
	pin(entry)
	frame:SetScale(home.scale)
	frame:ClearAllPoints()
	for _, point in ipairs(home.points) do frame:SetPoint(unpack(point)) end
	letGo(entry)
	frame:SetAlpha(entry.fades and 0 or home.alpha)
	if entry.fades then entry.fades, frame.showOnMouseover = nil, true end
end

function release(entry)
	if not entry.held then return end
	entry.held, entry.cell = false, nil
	if not try(putBack, entry) then entry.lost = true end
end

-- Scaled to a common width.
local function seat(entry, cell, size, x)
	local frame = entry.frame
	entry.cell = cell
	frame:SetParent(cell)
	unpin(entry)
	frame:SetFrameStrata(cell:GetFrameStrata())
	frame:SetFrameLevel(cell:GetFrameLevel() + 2)
	local w = Read(frame, "GetWidth") or 31
	frame:SetScale(w > 0 and size / w or 1)
	frame:ClearAllPoints()
	frame:SetPoint("CENTER", cell, "LEFT", x / frame:GetScale(), 0)
	stayVisible(entry)
	grip(entry)
end

function C.Place(entry, ...)
	if not try(seat, entry, ...) then giveUp(entry) end
end

-- x, y in screen pixels.
function C.Carry(frame, x, y)
	try(function()
		local scale = frame:GetEffectiveScale()
		frame:ClearAllPoints()
		frame:SetPoint("CENTER", UIParent, "BOTTOMLEFT", x / scale, y / scale)
	end)
end

-- "staying" is a set of entries to keep in place.
function C.Unplace(staying)
	for _, entry in ipairs(C.list) do
		if entry.held and not (staying and staying[entry]) and Read(entry.frame, "GetParent") ~= C.shelf then try(shelve, entry) end
	end
end

function C.Apply()
	for _, entry in ipairs(C.list) do
		if wantsShelf(entry) then hold(entry) else release(entry) end
	end
	ns.Say("BUTTONS")
end

-- Entries for the menu. A button hidden by its own addon is skipped.
function C.InDrawer()
	local list = {}
	for _, entry in ipairs(C.list) do
		if entry.held and C.State(entry) ~= "hidden" and Read(entry.frame, "IsShown") ~= false then list[#list + 1] = entry end
	end
	return list
end

-- Loaded addons without a button that have a compartment function or a settings page.
function C.Launchers()
	local list, owned = {}, {}
	if not ns.db.buttons.others then return list end
	for _, entry in ipairs(C.list) do
		-- Hidden by its addon: treat as having no button. Hidden here: the user does not want to see it.
		if Read(entry.frame, "IsShown") ~= false or C.State(entry) == "hidden" then owned[ns.Addons.Family(entry.owner) or 0] = true end
	end
	for _, family in ipairs(ns.Addons.List()) do
		if not owned[family] and family.name ~= ns.folder and Call(C_AddOns.IsAddOnLoaded, family.name) and O.CanOpen(family.name) then list[#list + 1] = family end
	end
	return list
end

-- Returns favorites in the user's order, then the rest.
function C.Menu()
	local rest, places = {}, {}
	local function sort(list)
		for _, item in ipairs(list) do
			local at = favorite(item)
			if at then places[at] = item else rest[#rest + 1] = item end
		end
	end
	sort(C.InDrawer())
	sort(C.Launchers())
	local favorites = {}
	for i = 1, #ns.db.buttons.favorites do favorites[#favorites + 1] = places[i] end
	return favorites, rest
end

-- Adds before "before" (or at the end), moves, or removes.
function C.SetFavorite(item, on, before)
	if item == before then return end
	local list = ns.db.buttons.favorites
	local at = favorite(item)
	if at then table.remove(list, at) end
	if on then table.insert(list, before and favorite(before) or #list + 1, keyOf(item)) end
	ns.Say("BUTTONS")
end

function C.CountAtMap()
	local n = 0
	for _, entry in ipairs(C.list) do
		if not entry.held and Read(entry.frame, "IsShown") then n = n + 1 end
	end
	return n
end

function C.SetOn(on)
	ns.db.buttons.gather = on
	if on and not C.IsOn() then ns.db.bag.shown = true end
	if not on then ns.Drawer.Close() end
	for _, entry in ipairs(C.list) do entry.returns, entry.lost = nil, nil end
	C.Scan()
	C.Apply()
	ns.MapButton.Update()
end

function C.SetState(entry, state)
	ns.db.buttons.state[entry.name] = (state == "map" or state == "hidden") and state or nil
	if state ~= "front" or not favorite(entry) then C.SetFavorite(entry, state == "front") end
	entry.returns, entry.lost = nil, nil
	C.Apply()
end

local due = false
local function refresh()
	due = false
	if C.Scan() or C.IsOn() then C.Apply() end
	-- GetMinimapShape may be defined after PLAYER_LOGIN.
	ns.MapButton.Place()
end
C.Refresh = refresh

-- Most buttons are created at login, some a few seconds later.
ns.On("PLAYER_LOGIN", function()
	C_Timer.After(1, refresh)
	C_Timer.After(8, refresh)
	local lib = LibStub and LibStub("LibDBIcon-1.0", true)
	if lib and lib.RegisterCallback then
		lib.RegisterCallback(C, "LibDBIcon_IconCreated", function()
			-- Fires once per button; batch it.
			if due then return end
			due = true
			C_Timer.After(0.1, refresh)
		end)
	end
end)

-- Some addons save their button position on logout.
ns.On("PLAYER_LOGOUT", function()
	for _, entry in ipairs(C.list) do release(entry) end
end)
