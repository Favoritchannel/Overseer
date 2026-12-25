local folder, ns = ...
local O, L = ns.Owner, ns.L
local Plain, Call = ns.Plain, ns.Call

-- Session log of what addons did: CVar changes, errors, sounds, chat output. Not saved.
local J = { items = {}, unseen = 0 }
ns.Journal = J

local LIMIT = 150
local byKey = {}
local order = 0

local function isNoise(item)
	return item.kind == "sound" or item.kind == "chat"
end

-- Evict sounds and chat first so they cannot push out errors.
local function forgetOldest()
	local oldest
	for i, item in ipairs(J.items) do
		local best = J.items[oldest]
		if not best or (isNoise(item) and not isNoise(best)) or (isNoise(item) == isNoise(best) and item.order < best.order) then oldest = i end
	end
	byKey[J.items[oldest].key] = nil
	table.remove(J.items, oldest)
end

-- The badge filter is a user setting.
local function wanted(item)
	local badge = ns.db and ns.db.map.badge or "all"
	if badge == "error" then return item.kind == "error" or item.kind == "blocked" end
	return badge == "all" and not isNoise(item)
end

local seenAt = 0
-- An addon that puts the old value back has changed nothing.
local function forget(item)
	byKey[item.key] = nil
	for i, one in ipairs(J.items) do
		if one == item then table.remove(J.items, i) break end
	end
	if item.first > seenAt and wanted(item) then J.unseen = math.max(J.unseen - 1, 0) end
end

function J.Add(item)
	local key = item.kind .. "\1" .. item.owner .. "\1" .. item.what
	order = order + 1
	local known = byKey[key]
	if known then
		known.count = known.count + 1
		-- The user changed the value in between: that is the one to restore.
		if item.old ~= known.new then known.old = item.old end
		known.order = order
		known.time = GetTime()
		known.new = item.new
		known.text = item.text or known.text
		item = known
		if item.kind == "setting" and item.old == item.new then forget(item) end
	else
		item.key, item.count, item.order, item.first, item.time = key, 1, order, order, GetTime()
		byKey[key] = item
		J.items[#J.items + 1] = item
		if #J.items > LIMIT then
			forgetOldest()
		end
		if wanted(item) then J.unseen = J.unseen + 1 end
	end
	ns.Say("JOURNAL")
	return item
end

function J.List(kind, owner)
	local list = {}
	for _, item in ipairs(J.items) do
		if (not kind or item.kind == kind) and (not owner or item.owner == owner) then list[#list + 1] = item end
	end
	table.sort(list, function(a, b) return a.order > b.order end)
	return list
end

function J.CountKind(kind)
	local n = 0
	for _, item in ipairs(J.items) do
		if item.kind == kind then n = n + 1 end
	end
	return n
end

function J.CountErrors()
	return J.CountKind("error") + J.CountKind("blocked")
end

function J.MarkSeen()
	seenAt = order
	if J.unseen == 0 then return end
	J.unseen = 0
	ns.Say("SEEN")
end

-- UTF-8 safe.
function ns.Shorten(text, bytes, ending)
	if #text <= bytes then return text end
	local cut = bytes
	while cut > 0 and text:byte(cut + 1) >= 128 and text:byte(cut + 1) < 192 do cut = cut - 1 end
	return text:sub(1, cut) .. (ending or "...")
end

-- Drops the subtitle first, then whole words.
function ns.ShortTitle(text, letters)
	local function long(s) return select(2, s:gsub("[^\128-\191]", "")) > letters end
	if not long(text) then return text end
	local name = text:match("^(..-):%s") or text:match("^(..-)%s[%-|]%s")
	if name then text = name end
	while long(text) do
		local shorter = text:match("^(.+)%s")
		if not shorter then return ns.Shorten(text, letters, "") end
		text = shorter
	end
	return (text:gsub("[%s%-|:,]+$", ""))
end

----------------------------------------------------------------------------------------------------
-- CVars
----------------------------------------------------------------------------------------------------

-- Last known values by lower-case name; the hooks only see the new value.
local values = {}

local function readAll()
	for _, command in ipairs(Call(ConsoleGetAllCommands) or {}) do
		local name = Plain(command.command)
		if type(name) == "string" then values[name:lower()] = Call(C_CVar.GetCVar, name) end
	end
end

-- If graphics are lowered here, the saved value is updated as well.
local function writeKept(cvar, value)
	ns.WriteCVar(cvar, value)
	ns.Graphics.NoteOwn(cvar, value)
end

local defended = {}
local DEFENCES = 3

local function defend(item, cvar)
	local key = item.key
	defended[key] = (defended[key] or 0) + 1
	-- Give up after DEFENCES rounds.
	if defended[key] > DEFENCES then
		item.lost = true
		return
	end
	C_Timer.After(0, function()
		ns.AfterCombat("keep:" .. cvar, function()
			local mine = ns.db.keep[cvar]
			if mine then writeKept(cvar, mine) end
		end)
	end)
end

-- The only place that writes CVars; "writing" lets the hook skip our own calls.
function ns.WriteCVar(name, value)
	ns.writing = true
	pcall(C_CVar.SetCVar, name, tostring(value))
	ns.writing = nil
	values[name:lower()] = Call(C_CVar.GetCVar, name)
end

local function onSettingWritten(name)
	name = Plain(name)
	if type(name) ~= "string" or ns.writing then return end
	local cvar = name:lower()
	local before = values[cvar]
	if before == nil then return end
	local now = Call(C_CVar.GetCVar, name)
	if now == nil then return end
	if now == before then
		-- Lowered by us, and the user picked the same value: still a choice.
		if ns.Graphics.IsLowered(cvar) and O.NearestAddon(debugstack(3, 14, 14)) == ns.GAME then ns.Say("CVAR", cvar, now, ns.GAME) end
		return
	end
	values[cvar] = now
	local owner = O.NearestAddon(debugstack(3, 14, 14))
	if not owner or not ns.db then return end
	-- For a lowered CVar the old value is the user's, not ours.
	local own = ns.Graphics.OwnValue(cvar)
	ns.Say("CVAR", cvar, now, owner)
	if owner == ns.GAME then
		-- Changed in the game options: hold the new value instead.
		if ns.db.keep[cvar] then ns.db.keep[cvar] = now end
		return
	end
	if own and own == tonumber(now) then return end
	local item = J.Add({ kind = "setting", owner = owner, what = cvar, old = own and tostring(own) or before, new = now })
	if ns.db.keep[cvar] and ns.db.keep[cvar] ~= now then defend(item, cvar) end
end

hooksecurefunc(C_CVar, "SetCVar", onSettingWritten)
if C_CVar.SetCVarBitfield then hooksecurefunc(C_CVar, "SetCVarBitfield", onSettingWritten) end

-- CVAR_UPDATE also covers changes made by the client. Deferred so that the hook sees the old value first.
local touched, waiting = {}, false
ns.On("CVAR_UPDATE", function(name)
	name = Plain(name)
	if type(name) ~= "string" then return end
	touched[name:lower()] = true
	if waiting then return end
	waiting = true
	C_Timer.After(0, function()
		waiting = false
		for cvar in pairs(touched) do
			local now = Call(C_CVar.GetCVar, cvar)
			if values[cvar] ~= nil and now ~= nil and values[cvar] ~= now then
				values[cvar] = now
				ns.Say("CVAR", cvar, now, nil)
			end
		end
		wipe(touched)
	end)
end)

function J.SettingName(cvar)
	return L["CVAR_" .. cvar] or cvar
end

-- Treat 0/1 as off/on only if the other value is 0 or 1 as well.
function J.SettingValue(value, other)
	if other == "0" or other == "1" then
		if value == "1" then return L.ON end
		if value == "0" then return L.OFF end
	end
	return tostring(value)
end

function J.KeptValue(cvar)
	return J.SettingValue(ns.db.keep[cvar], Call(C_CVar.GetCVarDefault, cvar))
end

function J.Keep(item)
	ns.db.keep[item.what] = item.old
	defended[item.key] = nil
	item.lost = nil
	ns.AfterCombat("keep:" .. item.what, function() writeKept(item.what, item.old) end)
	ns.Say("JOURNAL")
end

function J.StopKeeping(cvar)
	ns.db.keep[cvar] = nil
	ns.Say("JOURNAL")
end

----------------------------------------------------------------------------------------------------
-- Errors
----------------------------------------------------------------------------------------------------

local function addError(message, stack)
	message, stack = Plain(message), Plain(stack)
	if type(message) ~= "string" then return end
	stack = type(stack) == "string" and stack or ""
	local owner = message:find(folder .. "[\\/]") and folder or O.NearestAddon(message)
	if not owner or owner == ns.GAME then owner = O.NearestAddon(stack) or owner or ns.GAME end
	local short = O.Strip(message:gsub("^.-[Aa]dd[Oo]ns[\\/]", "", 1))
	J.Add({ kind = "error", owner = owner, what = ns.Shorten(short, 200), text = message .. "\n\n" .. stack })
end

if ScriptErrorsFrame and ScriptErrorsFrame.DisplayMessageInternal then
	hooksecurefunc(ScriptErrorsFrame, "DisplayMessageInternal", function(_, message, kind, stack)
		-- 0 = error, 1 = warning
		if Plain(kind) == 0 then addError(message, stack) end
	end)
end

-- With an error grabber installed ScriptErrorsFrame never sees the error.
if EventRegistry then
	EventRegistry:RegisterCallback("BugGrabber.BugGrabbed", function(_, id)
		local found = BugGrabber and Call(BugGrabber.GetErrorByID, BugGrabber, id)
		if type(found) == "table" then addError(found.message, found.stack) end
	end, J)
end

local function onBlocked(addon, what)
	addon, what = Plain(addon), Plain(what)
	if type(addon) ~= "string" or addon == "" then return end
	J.Add({ kind = "blocked", owner = addon, what = type(what) == "string" and what or "?" })
end
ns.On("ADDON_ACTION_BLOCKED", onBlocked)
ns.On("ADDON_ACTION_FORBIDDEN", onBlocked)

----------------------------------------------------------------------------------------------------
-- Sounds
----------------------------------------------------------------------------------------------------

-- debugstack is the expensive part; skip repeats within a second.
local heardAt = {}
local function onSound(sound, isFile)
	sound = Plain(sound)
	if not sound or not ns.db or not ns.db.watch.sound then return end
	local now = GetTime()
	if now - (heardAt[sound] or -9) < 1 then return end
	heardAt[sound] = now
	local owner = O.NearestAddon(debugstack(3, 12, 12))
	if owner and owner ~= ns.GAME then
		J.Add({ kind = "sound", owner = owner, what = tostring(sound), sound = sound, file = isFile })
	end
end

local function hookSound(where, name, isFile)
	if where[name] then
		hooksecurefunc(where, name, function(sound) onSound(sound, isFile) end)
	end
end
hookSound(_G, "PlaySound", false)
hookSound(_G, "PlaySoundFile", true)
if C_Sound then hookSound(C_Sound, "PlaySound", false) end

function J.Mute(item)
	ns.db.mute[item.what] = item.owner
	Call(MuteSoundFile, item.sound)
	ns.Say("JOURNAL")
end

function J.Unmute(what)
	ns.db.mute[what] = nil
	Call(UnmuteSoundFile, tonumber(what) or what)
	ns.Say("JOURNAL")
end

function J.PlayAgain(item)
	if item.file then PlaySoundFile(item.sound, "Master") else PlaySound(item.sound, "Master") end
end

----------------------------------------------------------------------------------------------------
-- Chat output
----------------------------------------------------------------------------------------------------

-- Limit of traced lines per second, because of debugstack.
local MOST = 40
local second, looked = 0, 0

local function onChatLine(_, text)
	text = Plain(text)
	if type(text) ~= "string" or not ns.db or not ns.db.watch.chat then return end
	local now = math.floor(GetTime())
	if now ~= second then second, looked = now, 0 end
	looked = looked + 1
	if looked > MOST then return end
	local stack = Plain(debugstack(3, 20, 20))
	-- Player chat comes from the chat frame's own event handler. A chat addon may replace MessageEventHandler and
	-- vanish from the trace with a tail call, so the file of OnEvent counts too.
	if type(stack) ~= "string" or stack:find("MessageEventHandler", 1, true)
		or stack:find("Blizzard_ChatFrameBase[\\/]Shared[\\/]ChatFrame%.lua") then return end
	-- An addon that wraps AddMessage sits in every trace. The author of the line is whoever called the outermost one.
	local owner = O.NearestAddon(stack:match(".*in function ['`]AddMessage'(.*)")) or O.NearestAddon(stack)
	if not owner or owner == ns.GAME then return end
	text = O.Strip(text)
	if text == "" then return end
	-- Collapse lines that differ only in numbers.
	J.Add({ kind = "chat", owner = owner, what = ns.Shorten((text:gsub("%d+", "#")), 60), text = text })
end

----------------------------------------------------------------------------------------------------

ns.Listen("READY", function()
	readAll()
	for sound in pairs(ns.db.mute) do Call(MuteSoundFile, tonumber(sound) or sound) end
	if DEFAULT_CHAT_FRAME then hooksecurefunc(DEFAULT_CHAT_FRAME, "AddMessage", onChatLine) end
end)

-- Per-character CVars arrive after ADDON_LOADED.
ns.On("VARIABLES_LOADED", readAll)

-- May have been overwritten while the addon was disabled.
ns.On("PLAYER_LOGIN", function()
	for cvar, mine in pairs(ns.db.keep) do
		if Call(C_CVar.GetCVar, cvar) ~= mine then
			ns.AfterCombat("keep:" .. cvar, function() writeKept(cvar, mine) end)
		end
	end
end)
