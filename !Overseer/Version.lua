local folder, ns = ...
local Plain, Call = ns.Plain, ns.Call

-- Addons cannot go online, so copies of Overseer tell each other their version over the hidden addon channel of the
-- guild and the group. Whoever hears an older one answers. Senders are not kept.
local V = {}
ns.Version = V

local PREFIX = "Overseer"
local REST = 60
local WHERE = { GUILD = "GUILD", PARTY = "GROUP", RAID = "GROUP", INSTANCE_CHAT = "GROUP" }

V.mine = Call(C_AddOns.GetAddOnMetadata, folder, "Version") or ""
V.link = Call(C_AddOns.GetAddOnMetadata, folder, "X-Website") or ""

local function rank(version)
	local major, minor, patch = tostring(version):match("^(%d%d?)%.(%d%d?)%.(%d%d?)$")
	if major then return major * 10000 + minor * 100 + patch end
end

local function channel(where)
	if where == "GUILD" then return IsInGuild() and "GUILD" end
	if IsInGroup(LE_PARTY_CATEGORY_INSTANCE) then return "INSTANCE_CHAT" end
	return IsInRaid() and "RAID" or IsInGroup() and "PARTY"
end

local due, sentAt = {}, {}
local function tell(where, delay)
	if due[where] then return end
	due[where] = true
	C_Timer.After(math.max(delay, (sentAt[where] or -REST) + REST - GetTime()), function()
		if not due[where] then return end
		due[where] = nil
		local to = channel(where)
		if not to or not ns.db.updates or Call(C_ChatInfo.InChatMessagingLockdown) then return end
		sentAt[where] = GetTime()
		Call(C_ChatInfo.SendAddonMessage, PREFIX, V.mine, to)
	end)
end

function V.Newer()
	return ns.db.updates and V.newest or nil
end

function V.SetOn(on)
	ns.db.updates = on
	if on then
		tell("GUILD", 1)
		tell("GROUP", 1)
	end
	ns.Say("VERSION")
end

ns.On("CHAT_MSG_ADDON", function(prefix, text, from)
	if Plain(prefix) ~= PREFIX or not ns.db.updates then return end
	local where = WHERE[Plain(from) or ""]
	local mine, theirs = rank(V.mine), rank(Plain(text))
	-- Anyone can send anything. A leap of several major versions is a joke.
	if not where or not mine or not theirs or theirs >= mine + 20000 then return end
	if theirs < mine then
		-- A random wait, so that a guild does not answer in chorus.
		tell(where, math.random(20, 80) / 10)
		return
	end
	due[where] = nil
	if theirs > (rank(V.newest) or mine) then
		V.newest = text
		ns.Say("VERSION")
	end
end)

ns.On("PLAYER_LOGIN", function()
	Call(C_ChatInfo.RegisterAddonMessagePrefix, PREFIX)
	tell("GUILD", 15)
	tell("GROUP", 15)
end)
ns.On("GROUP_JOINED", function() tell("GROUP", 5) end)
