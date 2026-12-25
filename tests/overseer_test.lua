-- Behaviour of the addon in the stand-in client. Run one group: lua overseer_test.lua graphics, or all of them.
package.path = "tests/?.lua;" .. package.path
local lua = arg[-1] or "lua"
local only = arg[1]
local groups = {}
local function group(name, f) groups[name] = f end

if not only then
	local bad = 0
	for _, name in ipairs({ "core", "owner", "journal", "addons", "hunt", "places", "graphics", "auto", "collector", "screens", "pointer", "rest", "hands", "aside", "verdict", "buttons", "goal", "sturdy", "keys", "version", "menu" }) do
		local command = '"' .. lua .. '" tests/overseer_test.lua ' .. name
		-- cmd.exe drops the outer pair of quotes.
		local code = os.execute(package.config:sub(1, 1) == "\\" and '"' .. command .. '"' or command)
		if code ~= 0 then bad = bad + 1 end
	end
	print(bad == 0 and "all groups passed" or bad .. " groups failed")
	os.exit(bad == 0 and 0 or 1)
end

local say = print
local client = require("client")
require("world")(client)
local ns, G, U, P, J, A
local passed, failed = 0, 0
local function check(ok, what)
	if ok then passed = passed + 1 else
		failed = failed + 1
		say("FAILED " .. only .. ": " .. what .. "  (line " .. debug.getinfo(2, "l").currentline .. ")")
	end
end
local function same(a, b, what) check(a == b, what .. ": got " .. tostring(a) .. ", wanted " .. tostring(b)) end
local function start(db)
	ns = client.load("!Overseer")
	OverseerDB = db
	client.login()
	G, U, P, J, A = ns.Graphics, ns.Auto, ns.Places, ns.Journal, ns.Addons
	client.pass(1)
end
local function by(addon, f)
	client.stack = "[Interface/AddOns/" .. addon .. "/Core.lua]:12: in function"
	f()
	client.stack = nil
end
local function cv(name) return tonumber(C_CVar.GetCVar(name)) end
local function moveMouse() client.cx = (client.cx or 500) + 1 end
-- Plays for a while with the mouse in motion, second by second.
local function play(seconds, fps)
	for _ = 1, seconds do
		if fps then client.fps = type(fps) == "function" and fps() or fps end
		moveMouse()
		client.pass(1, 0.25)
	end
end

group("core", function()
	start({ goal = "broken", mode = { world = 5 }, keep = false, meter = { x = 3, y = 4 } })
	same(ns.db.goal, 60, "a damaged number is replaced")
	same(ns.db.mode.world, "own", "a damaged entry is replaced")
	same(ns.db.meter.x, 3, "healthy entries survive")
	-- Each language keeps its own font, and a choice that cannot be used falls back to one with all the letters.
	same(ns.Font().id, "game", "the font of the game")
	ns.ChangeFont("morpheus") ns.ChangeLanguage("ru") same(ns.Font().id, "game", "another language, another font")
	ns.ChangeFont("ptsans") ns.ChangeLanguage("en") same(ns.Font().id, "morpheus", "remembered for the first")
	ns.db.fonts.pl = "morpheus" ns.ChangeLanguage("pl") same(ns.Font().id, "nimrod", "a font without the letters is not used")
	ns.db.fonts.en = 7 ns.ChangeLanguage("en") same(ns.Font().id, "game", "nor a damaged choice")
	ns.db.fonts = {}
	same(ns.Count(1, "BUTTONS"), "1 button", "English one")
	same(ns.Count(5, "BUTTONS"), "5 buttons", "English many")
	ns.ChangeLanguage("ru")
	for n, want in pairs({ [1] = "1 кнопка", [2] = "2 кнопки", [5] = "5 кнопок", [11] = "11 кнопок", [12] = "12 кнопок", [21] = "21 кнопка", [111] = "111 кнопок" }) do same(ns.Count(n, "BUTTONS"), want, "Russian forms") end
	same(ns.Number(1.25, 1):sub(2, 2), ",", "Russian decimal comma")
	same(ns.Shorten("привет", 5, ""), "пр", "letters are never split")
	same(ns.ShortTitle("Plates: a very long title", 12), "Plates", "a long title loses its subtitle")
	same(ns.ShortTitle("Plates and other things", 12), "Plates and", "or ends at a word")
	same(ns.ShortTitle("Плашки врагов", 13), "Плашки врагов", "letters are counted, not bytes")
	local forms = {
		pl = { [1] = "1 przycisk", [3] = "3 przyciski", [13] = "13 przycisków", [21] = "21 przycisków", [22] = "22 przyciski" },
		uk = { [21] = "21 кнопка", [3] = "3 кнопки", [12] = "12 кнопок" },
		fr = { [0] = "0 bouton", [1] = "1 bouton", [2] = "2 boutons" }, de = { [0] = "0 Knöpfe", [1] = "1 Knopf" },
	}
	for lang, all in pairs(forms) do
		ns.ChangeLanguage(lang)
		for n, want in pairs(all) do same(ns.Count(n, "BUTTONS"), want, lang .. " forms") end
	end
	for code, lang in pairs({ deDE = "de", esMX = "es", ptBR = "pt", ruRU = "ru", koKR = "en", enUS = "en" }) do
		client.locale = code
		ns.SetLanguage("auto") same(ns.lang, lang, "the language of a " .. code .. " game")
	end
	client.locale = nil
	ns.SetLanguage("nonsense") same(ns.lang, "en", "an unknown language falls back")
	ns.SetLanguage("pl")
	for _, text in pairs(ns.L) do client.lines({ text = ns.GameText(text), size = 12, w = 200 }) end
	local function shape(text) local out = {} for spec in text:gmatch("%%[%d%.]*[sd%%]") do out[#out + 1] = spec end return table.concat(out, " ") end
	for lang, texts in pairs(ns.locales) do
		for key, text in pairs(ns.locales.en) do
			check(texts[key], lang .. " lacks " .. key)
			same(shape(texts[key] or ""), shape(text), lang .. " " .. key .. " takes the same values")
		end
		for key in pairs(texts) do check(ns.locales.en[key], lang .. " has a leftover " .. key) end
	end
	ns.ChangeLanguage("de") ns.Window.Open() ns.ChangeLanguage("fr")
	check(OverseerWindow:IsShown(), "Escape finds the new window after a change of language")
	local named = 0 for _, name in ipairs(UISpecialFrames) do if name == "OverseerWindow" then named = named + 1 end end
	same(named, 1, "and only once")
	ns.Window.Close()
	client.fire("PLAYER_REGEN_DISABLED")
	check(ns.InCombat(), "a fight counts from its announcement")
	client.fire("PLAYER_REGEN_ENABLED")
	local ran = 0
	client.combat = true
	ns.AfterCombat("x", function() ran = ran + 1 end)
	ns.AfterCombat("x", function() ran = ran + 10 end)
	same(ran, 0, "nothing runs in combat")
	client.combat = false
	client.fire("PLAYER_REGEN_ENABLED")
	same(ran, 10, "only the newest job runs")
	same(ns.Read({ f = function() return client.SECRET end }, "f"), nil, "secret values never get through")
	-- Every font that is offered for a language has all its letters and fits the same places.
	for lang, texts in pairs(ns.locales) do for _, font in ipairs(ns.FontsFor(lang)) do
		local size, face = math.floor(12 * (font.scale or 1) + 0.5), font.titles and "game" or font.id
		-- What a drop-down button may show has to fit on its one line.
		for room, keys in pairs({ [146] = { "MODE_auto", "MODE_own", "MODE_half", "MODE_light", "MODE_custom" }, [136] = { "PLACE_FOLLOW" }, [110] = { "LANG_AUTO" }, [116] = { "HAND_OWN", "HAND_LOWER" },
			[130] = { "GOAL" }, [156] = { "SORT_NAME", "SORT_COST", "SORT_ON", "SORT_OFF" }, [166] = { "SCOPE_ONE", "SCOPE_ALL", "STATE_drawer", "STATE_front", "STATE_map", "STATE_hidden" } }) do
			for _, key in ipairs(keys) do
				local text = texts[key]:gsub("%%d", key == "GOAL" and "144" or "10")
				check(#client.lines({ text = text, size = size, w = room, face = face }) == 1, lang .. " " .. font.id .. " " .. key .. " fits its button: " .. text)
			end
		end
		for key, text in pairs(texts) do client.lines({ text = text, size = size, w = 200, face = font.id }) passed = passed + 1 end
	end end
end)

group("owner", function()
	start()
	local O = ns.Owner
	same(O.NearestAddon("[Interface/AddOns/SomeAddon/Libs/SomeLib/SomeLib.lua]:1\n[Interface/AddOns/Mapkeeper/Core.lua]:9"), "Mapkeeper", "libraries are passed over")
	same(O.NearestAddon("[Interface/AddOns/Blizzard_X/a.lua]:1"), ns.GAME, "the game's own code")
	same(O.NearestAddon("[Interface/AddOns/!Overseer/Core.lua]:1\n[Interface/AddOns/Mapkeeper/Core.lua]:9"), "Mapkeeper", "never itself")
	same(O.NearestAddon(client.SECRET), nil, "a secret stack is no stack")
	same(O.OfFrame(LibDBIcon10_Meterly), "Meterly", "a shared-library button goes to its addon")
	same(O.Match("bag ledger"), "BagLedger", "titles match without colours and spaces")
	same(O.Title("BagLedger"), "Bag Ledger", "title without colours")
	client.source = "Interface/AddOns/Mapkeeper/Core.lua:3"
	local mine = CreateFrame("Frame", nil, UIParent)
	client.source = "Interface/AddOns/Blizzard_SharedXML/x.lua:3"
	local piece = CreateFrame("Button", nil, mine)
	same(O.OfFrame(piece), "Mapkeeper", "a template piece belongs to the window it sits in")
end)

group("journal", function()
	start()
	by("Platewright", function() C_CVar.SetCVar("nameplateMaxDistance", 41) end)
	local item = J.List("setting")[1]
	same(item.owner, "Platewright", "who changed it")
	same(item.old .. ">" .. item.new, "60>41", "from what to what")
	same(J.unseen, 1, "the badge counts it")
	J.Keep(item)
	same(cv("nameplateMaxDistance"), 60, "keep mine puts it back")
	by("Platewright", function() C_CVar.SetCVar("nameplateMaxDistance", 41) end)
	client.pass(0.1)
	same(cv("nameplateMaxDistance"), 60, "and holds it")
	client.combat = true
	by("Platewright", function() C_CVar.SetCVar("nameplateMaxDistance", 41) end)
	client.pass(0.1)
	same(cv("nameplateMaxDistance"), 41, "not during a fight")
	client.combat = false client.fire("PLAYER_REGEN_ENABLED")
	same(cv("nameplateMaxDistance"), 60, "but right after")
	for _ = 1, 6 do by("Platewright", function() C_CVar.SetCVar("nameplateMaxDistance", 41) end) client.pass(0.1) end
	check(item.lost, "it gives up on a stubborn addon")
	local writes = #client.writes
	by("Platewright", function() C_CVar.SetCVar("nameplateMaxDistance", 42) end) client.pass(1)
	same(#client.writes, writes + 1, "and stops fighting")
	J.StopKeeping("nameplatemaxdistance")
	J.Keep(item)
	by("Blizzard_Settings_Shared", function() C_CVar.SetCVar("nameplateMaxDistance", 50) end) client.pass(0.1)
	same(ns.db.keep.nameplatemaxdistance, "50", "the player's own change replaces the held value")
	ScriptErrorsFrame:DisplayMessageInternal("Interface/AddOns/BagLedger/Core.lua:2: boom", 0, "stack")
	ScriptErrorsFrame:DisplayMessageInternal("Interface/AddOns/BagLedger/Core.lua:2: boom", 0, "stack")
	ScriptErrorsFrame:DisplayMessageInternal("careful", 1, "stack")
	same(J.CountKind("error"), 1, "one error, warnings ignored")
	same(J.List("error")[1].count, 2, "counted twice")
	same(J.List("error")[1].owner, "BagLedger", "error owner")
	ScriptErrorsFrame:DisplayMessageInternal(client.SECRET, 0, client.SECRET)
	client.fire("ADDON_ACTION_BLOCKED", "Mapkeeper", "CastSpell()")
	same(J.CountKind("blocked"), 1, "blocked action")
	by("Meterly", function() PlaySoundFile("Interface\\x\\Bell.ogg") end)
	local sound = J.List("sound")[1]
	J.Mute(sound)
	check(client.muted["Interface\\x\\Bell.ogg"], "muted")
	J.Unmute(sound.what)
	check(not client.muted["Interface\\x\\Bell.ogg"], "unmuted")
	by("ChatTailor", function() DEFAULT_CHAT_FRAME:AddMessage("+25 gold") DEFAULT_CHAT_FRAME:AddMessage("+31 gold") end)
	DEFAULT_CHAT_FRAME:AddMessage("[Somebody]: hello")
	same(J.CountKind("chat"), 1, "addon lines only, numbers folded")
	client.stack = "[Interface/AddOns/ChatTailor/Core.lua]:5: in function\n[Interface/AddOns/Blizzard_ChatFrameBase/Mainline/ChatFrameOverrides.lua]:350: in function 'MessageEventHandler'"
	DEFAULT_CHAT_FRAME:AddMessage("[Somebody]: hi") client.stack = nil
	same(J.CountKind("chat"), 1, "people's words are not the chat addon's doing")
	-- RingTimer wraps AddMessage, ChatTailor replaces the message handler with a tail call.
	local wrapped = "[Interface/AddOns/RingTimer/Core.lua]:858: in function 'AddMessage'\n"
	local function line(stack, text) client.stack = wrapped .. stack DEFAULT_CHAT_FRAME:AddMessage(text) client.stack = nil end
	line("[Interface/AddOns/ChatTailor/Core.lua]:738: in function <Interface/AddOns/ChatTailor/Core.lua:560>\n[tail call]: ?\n"
		.. "[Interface/AddOns/Blizzard_ChatFrameBase/Shared/ChatFrame.lua]:14: in function <Interface/AddOns/Blizzard_ChatFrameBase/Shared/ChatFrame.lua:3>", "[Somebody]: psst")
	line("[Interface/AddOns/Blizzard_FrameXML/Shared/Some.lua]:5: in function 'Show'", "a line of the game")
	same(J.CountKind("chat"), 1, "a wrapper does not own people's words or the game's lines")
	line("[Interface/AddOns/Blizzard_PrintHandler/Blizzard_PrintHandler.lua]:70: in function <Interface/AddOns/Blizzard_PrintHandler/Blizzard_PrintHandler.lua:60>\n"
		.. "[C]: in function 'print'\n[Interface/AddOns/BagLedger/Core.lua]:9: in function 'Report'", "Bags sorted")
	same(J.List("chat", "BagLedger")[1] and J.List("chat", "BagLedger")[1].text, "Bags sorted", "the line belongs to its author, not to the wrapper")
	client.stack = "[Interface/AddOns/RingTimer/Core.lua]:432: in function 'Print'" DEFAULT_CHAT_FRAME:AddMessage("Ring shown") client.stack = nil
	same(#J.List("chat", "RingTimer"), 1, "the wrapper still owns what it prints itself")
	-- An addon changes a value, the player sets another one, the addon changes it again.
	by("Questline", function() C_CVar.SetCVar("Sound_MasterVolume", "0.1") end)
	by("Blizzard_Settings_Shared", function() C_CVar.SetCVar("Sound_MasterVolume", "0.5") end)
	by("Questline", function() C_CVar.SetCVar("Sound_MasterVolume", "0.1") end)
	for _, one in ipairs(J.List("setting", "Questline")) do same(one.old, "0.5", "going back means the player's latest value") end
	-- On and off again: nothing changed, so nothing to show, to count or to restore.
	J.MarkSeen()
	local settings = J.CountKind("setting")
	C_CVar.SetCVar("autoLootDefault", "0")
	J.MarkSeen()
	by("RingTimer", function() C_CVar.SetCVar("autoLootDefault", "1") end)
	same(J.CountKind("setting"), settings + 1, "a changed setting is listed")
	same(J.unseen, 1, "and counted as new")
	by("RingTimer", function() C_CVar.SetCVar("autoLootDefault", "0") end)
	same(J.CountKind("setting"), settings, "a setting that was put back is not a change")
	same(J.unseen, 0, "and not news")
	by("RingTimer", function() C_CVar.SetCVar("autoLootDefault", "1") end)
	same(J.List("setting", "RingTimer")[1].old, "0", "a later real change still knows the old value")
	for i = 1, 400 do client.now = client.now + 0.1 by("ChatTailor", function() DEFAULT_CHAT_FRAME:AddMessage("line " .. string.char(97 + i % 26) .. string.char(97 + i % 23) .. string.char(97 + i % 19)) end) end
	check(#J.items <= 150, "the list has an end")
	same(J.CountKind("error"), 1, "chatter does not push errors out")
	local asked, real = 0, debugstack
	debugstack = function(...) asked = asked + 1 return real(...) end
	for _ = 1, 300 do DEFAULT_CHAT_FRAME:AddMessage("spam") PlaySound(12) end
	debugstack = real
	check(asked <= 41, "a flood is not looked at line by line, got " .. asked)
end)

group("addons", function()
	start()
	same(#A.Family("Meterly").members, 3, "parts are folded in")
	local meterly = A.Family("Meterly_Skins")
	same(meterly.name, "Meterly", "a part leads to its addon")
	same(A.Top(1)[1].family.name, "Meterly", "dearest first")
	client.addons.Meterly_Compare.on = false
	A.Set(meterly, false)
	check(not A.IsOn("Meterly") and not A.IsOn("Meterly_Skins"), "off with its parts")
	A.Set(meterly, true)
	check(A.IsOn("Meterly") and A.IsOn("Meterly_Skins"), "back on with its parts")
	check(not A.IsOn("Meterly_Compare"), "a part switched off by hand stays off")
	A.Undo()
	same(A.CountChanged(), 0, "undo brings back the start")
	A.Set(A.Family("!Overseer"), false)
	check(A.IsOn("!Overseer"), "it never turns itself off")
	-- One addon is on only here, another only for the other characters.
	client.addons.Mapkeeper.alt, client.addons.Questline.on, client.addons.Questline.alt = false, false, true
	client.saveAddons()
	ns.Addons.SetScope(true)
	A.Set(A.Family("Mapkeeper"), false) A.Undo()
	check(client.addons.Mapkeeper.on and not client.addons.Mapkeeper.alt, "undo keeps what each character had")
	ns.Hunt.Start() while not ns.Hunt.State().found do ns.Hunt.Answer(false) end ns.Hunt.Finish(false)
	check(client.addons.Mapkeeper.on and not client.addons.Mapkeeper.alt and client.addons.Questline.alt and not client.addons.Questline.on, "so does a search")
	A.SetScope(false)
	local before = A.CountChanged()
	A.Set(A.Family("BagLedger"), false) A.SetScope(true) A.SetScope(false)
	same(A.CountChanged(), before + 1, "a waiting change survives a look at the other scope")
	A.Undo() A.Set(A.Family("Questline"), true)
	client.addons.Mapkeeper.needs = { "NotInstalled" }
	A.Set(A.Family("Mapkeeper"), true)
	same(#A.NeededBy(A.Family("Questline")), 0, "a missing dependency breaks nothing")
	A.SaveSet("Raid")
	A.Set(meterly, false)
	A.Set(A.Family("Questline"), false)
	A.Apply(ns.db.sets[1].on)
	check(A.IsOn("Meterly") and A.IsOn("Questline"), "a set restores what was on")
	check(not A.IsOn("Auctioneerly"), "and nothing else")
	-- Scrolling: a row stays with its addon, and no bar slides on the way.
	client.pass(5) ns.Window.Open("addons") client.pass(1)
	local rows, list = {}, nil
	for _, f in ipairs(client.frames) do if f.items and f.ScrollTo and f:IsVisible() then list = f end end
	for _, row in ipairs(list.rows) do rows[row] = row.item end
	list:ScrollTo(100, true)
	local kept, sliding, shown = 0, 0, {}
	for _, row in ipairs(list.rows) do
		if rows[row] and rows[row] == row.item then kept = kept + 1 end
		if row.bar.motion_share then sliding = sliding + 1 end
		if row.item then check(not shown[row.item], "every addon once") shown[row.item] = true end
	end
	check(kept >= #list.rows - 3, "rows stay with their addon while scrolling") same(sliding, 0, "bars stand still while scrolling")
	list:ScrollTo(0, true) ns.Window.Close()
	A.DeleteSet("Raid")
	same(#ns.db.sets, 0, "deleted")
end)

group("hunt", function()
	start()
	local H = ns.Hunt
	local names = {}
	for name in pairs(A.Enabled()) do names[#names + 1] = name end
	table.sort(names)
	local before = table.concat(names, ",")
	for _, culprit in ipairs({ "Mapkeeper", "Helper9", "Questline", "Meterly" }) do
		check(H.Start(), "starts")
		local steps = 1
		while not H.State().found and steps < 12 do
			check(A.IsOn("!Overseer"), "stays on itself")
			if H.Answer(A.IsOn(culprit)) then steps = steps + 1 end
		end
		same(H.State().found, culprit, "finds the culprit")
		check(steps <= 5, "in few reloads: " .. steps)
		H.Finish(false)
		local after = {}
		for name in pairs(A.Enabled()) do after[#after + 1] = name end
		table.sort(after)
		same(table.concat(after, ","), before, "everything is as before")
	end
	-- An addon that others need is found too, although they switch it on.
	client.addons.Mapkeeper.needs = { "Questline" }
	H.Start() while not H.State().found do H.Answer(A.IsOn("Questline")) end
	same(H.State().found, "Questline", "a needed addon is found") H.Finish(true)
	check(not A.IsOn("Questline"), "and goes off") A.Set(A.Family("Questline"), true) A.Set(A.Family("Mapkeeper"), true)
	client.addons.Mapkeeper.needs = nil
	H.Start() H.Stop()
	same(H.State(), nil, "can be stopped")
	H.Start() while not H.State().found do H.Answer(A.IsOn("Helper9")) end H.Finish(true)
	check(not A.IsOn("Helper9") and A.IsOn("Mapkeeper"), "only the culprit goes off")
end)

group("places", function()
	start()
	same(P.kind, "world", "Durotar is open world")
	client.walk(1454) client.pass(3) client.walk(1411) client.pass(10)
	same(P.kind, "world", "riding past a gate changes nothing")
	client.walk(1454) client.pass(10)
	same(P.key, "city:1454", "Orgrimmar is a capital")
	client.walk(1411) client.pass(10)
	client.walk(1454) client.pass(1) client.walk(1411) client.pass(4) client.walk(1454) client.pass(3)
	same(P.kind, "world", "a second look through the gate starts the wait again")
	client.walk(1411) client.pass(10)
	client.map = nil for _ = 1, 50 do client.fire("ZONE_CHANGED") end
	local waiting = #client.timers
	client.pass(5) check(#client.timers <= waiting and waiting < 5, "one question at a time while the map is unknown")
	client.walk(1413, true) client.pass(10)
	same(P.kind, "town", "an inn is a small town")
	client.travel(nil, { "Ragefire Chasm", "party", 389 })
	same(P.key, "dungeon:389", "a dungeon is known behind the loading screen")
	client.travel(nil, { "Molten Core", "raid", 409 })
	same(P.kind, "raid", "raid")
	client.travel(nil, { "Warsong Gulch", "pvp", 489 })
	same(P.kind, "pvp", "battleground")
end)

local function lightWrites(from) local n = 0 for i = from + 1, #client.writes do if client.writes[i].name:find("raphics") then n = n + 1 end end return n end

group("graphics", function()
	client.map = 1454
	start()
	client.pass(12)
	same(lightWrites(0), 0, "nothing is written until the player asks")
	G.SetMode("dungeon", "light")
	G.SetMode("raid", "half")
	G.SetMode("city", "light")
	client.pass(30)
	same(cv("graphicsShadowQuality"), 5, "shadows are not lowered in the open")
	same(cv("graphicsGroundClutter"), 1, "quiet settings are")
	local n = #client.writes
	client.pass(60)
	same(#client.writes, n, "nothing more is written")
	client.travel(nil, { "Ragefire Chasm", "party", 389 })
	same(cv("graphicsShadowQuality"), 0, "in a dungeon everything goes down")
	for i = n + 1, #client.writes do check(client.writes[i].loading, "and only behind the loading screen: " .. client.writes[i].name) end
	same(cv("graphicsParticleDensity"), 1, "particles never reach zero")
	client.travel(1411)
	same(cv("graphicsShadowQuality"), 5, "own look outside")
	client.pass(30)
	same(cv("graphicsGroundClutter"), 10, "all of it")
	-- A raid group in a capital is no raid.
	client.walk(1454) client.pass(40) n = #client.writes
	client.fire("GROUP_ROSTER_UPDATE") client.pass(20)
	same(#client.writes, n, "joining a raid group writes nothing")
	-- Combat.
	client.combat = true
	G.SetMode("city", "own") client.pass(30)
	same(#client.writes, n, "nothing during a fight")
	client.combat = false client.fire("PLAYER_REGEN_ENABLED") client.pass(30)
	same(cv("graphicsGroundClutter"), 10, "after it, everything")
	-- The player's own change wins.
	G.SetMode("city", "light") client.pass(30)
	by("Blizzard_Settings_Shared", function() C_CVar.SetCVar("graphicsGroundClutter", 7) end) client.pass(30)
	same(cv("graphicsGroundClutter"), 7, "the player's hand is respected")
	client.travel(nil, { "Ragefire Chasm", "party", 389 }) client.travel(1411) client.pass(30)
	same(cv("graphicsGroundClutter"), 7, "and is the look that comes back")
	-- Another graphics addon.
	client.walk(1454) client.pass(40)
	by("Mapkeeper", function() C_CVar.SetCVar("graphicsSSAO", 2) end)
	same(G.rival, "Mapkeeper", "a rival is noticed") client.pass(40)
	same(cv("graphicsGroundClutter"), 7, "what was lowered comes back") same(cv("graphicsSSAO"), 2, "what the rival set stays")
	n = #client.writes
	client.travel(nil, { "Ragefire Chasm", "party", 389 }) client.pass(20)
	same(#client.writes, n, "and not fought")
	G.SetMode("raid", "half")
	check(not G.rival, "a new choice takes over again")
	by("Blizzard_Settings_Shared", function() C_CVar.SetCVar("graphicsSSAO", 4) end)
	-- Riding out of the city; the loading screen comes before the look is back.
	client.travel(1454) client.pass(40) same(cv("graphicsEnvironmentDetail"), 1, "lowered in the city")
	client.moving = true client.walk(1411) client.pass(20)
	client.fire("LOADING_SCREEN_ENABLED") client.pass(5) client.fire("LOADING_SCREEN_DISABLED") client.pass(1)
	client.moving = false client.pass(40)
	same(cv("graphicsEnvironmentDetail"), 10, "a loading screen in between loses nothing")
	-- The same with another graphics addon in between.
	client.walk(1454) client.pass(40)
	client.moving = true client.walk(1411) client.pass(20)
	by("Mapkeeper", function() C_CVar.SetCVar("graphicsDepthEffects", 1) end)
	client.moving = false client.pass(40)
	same(cv("graphicsEnvironmentDetail"), 10, "nor does a rival") same(G.own, nil, "and nothing is left to do")
	G.SetMode("city", "light")
	by("Blizzard_Settings_Shared", function() C_CVar.SetCVar("graphicsDepthEffects", 3) end)
	-- The player picks exactly the lowered value.
	client.walk(1454) client.pass(40)
	by("Blizzard_Settings_Shared", function() C_CVar.SetCVar("graphicsSpellDensity", 1) end)
	client.walk(1411) client.pass(40)
	same(cv("graphicsSpellDensity"), 1, "a choice equal to the lowered value is a choice")
	by("Blizzard_Settings_Shared", function() C_CVar.SetCVar("graphicsSpellDensity", 5) end)
	-- Logging out.
	client.travel(nil, { "Ragefire Chasm", "party", 389 })
	client.fire("PLAYER_LOGOUT")
	same(cv("graphicsShadowQuality"), 5, "own look on the way out")
	same(cv("shadowTextureSize"), 2048, "fine settings too")
	-- By hand.
	client.travel(1411) G.SetAll("own") client.pass(30)
	G.SetMode("world", "custom") G.SetCustom("world", "ShadowQuality", 2) client.pass(20)
	same(cv("graphicsShadowQuality"), 2, "by hand may lower anything")
	G.SetCustom("world", "ShadowQuality", nil) client.pass(20)
	same(cv("graphicsShadowQuality"), 5, "mine is mine again")
	for _, preset in ipairs(G.PRESETS) do G.ApplyPreset(preset) check(G.IsPreset(preset), "preset " .. preset.id) end
	G.SetAll("own") client.pass(30)
	same(cv("graphicsGroundClutter"), 7, "my look")
	check(not G.Active(), "off is off")
	for _, w in ipairs(client.writes) do check(not w.combat, "no write in combat: " .. w.name) end
end)

group("auto", function()
	client.map = 1454
	start()
	G.SetAll("auto")
	check(U.IsOn(), "sampling runs only for auto")
	-- A capital where lighter graphics help.
	play(400, function() return G.level == "own" and 40 or G.level == "half" and 52 or 70 end)
	local city = ns.db.learned["city:1454"]
	same(city.pick, "light", "the look that helps is kept") same(city.why, "helps", "and why")
	-- The same look comes back on the next visit without measuring again.
	client.travel(1411) play(20, 140) client.travel(1454) play(20, 60)
	same(G.level, "light", "remembered")
	-- A capital held back by the processor.
	client.maps[1456] = { name = "Thunder Bluff", parentMapID = 1414 }
	client.travel(1456)
	play(600, function() return G.level == "own" and 40 or 41 end)
	same(ns.db.learned["city:1456"].why, "useless", "no gain, no change") same(G.level, "own", "own look stays")
	-- Enough frames.
	client.travel(1411) play(100, 140)
	same(ns.db.learned.world.why, "enough", "world is fine")
	-- An inn is no capital, unless frames drop there.
	client.walk(1413, true) play(100, 130)
	check(not ns.db.learned["town:1413"].busy, "a quiet inn")
	client.maps[1412] = { name = "Bloodhoof", parentMapID = 1414 }
	client.walk(1412, true) play(120, function() return G.level == "own" and 35 or 58 end)
	check(ns.db.learned["town:1412"].busy, "a crowded one is measured on its own")
	check(G.level ~= "own", "and helped")
	-- A minimised game teaches nothing.
	client.fps = 30 client.travel(nil, { "Ragefire Chasm", "party", 389 })
	client.pass(300, 0.5)
	local dungeon = ns.db.learned["dungeon:389"]
	check(not dungeon or not dungeon.own or dungeon.own.n < 5, "background frames are not counted")
	-- A new goal is judged by what has been measured already.
	local measured = ns.db.learned.world.own.fps
	U.SetGoal(165) check(measured < 165 * 0.95, "for the next line")
	same(ns.db.learned.world.why, "trying", "a higher goal, a new judgement") same(ns.db.learned.world.own.fps, measured, "without measuring again")
	U.SetGoal(60) same(ns.db.learned.world.why, "enough", "and back") U.SetGoal(120)
	-- The trial.
	client.travel(1454) play(20, 60) client.fps = 60
	local result
	ns.Listen("TRIAL", function(r) result = r end)
	check(U.StartTrial(), "a trial starts")
	for _ = 1, 30 do client.fps = G.level == "own" and 60 or 90 client.pass(1) end
	check(result and math.abs(result.gain - 0.5) < 0.05, "and measures the difference")
	check(U.StartTrial(), "again")
	client.combat = true client.fire("PLAYER_REGEN_DISABLED")
	check(not G.trial, "a fight ends it")
	client.combat = false client.fire("PLAYER_REGEN_ENABLED") client.pass(30)
	G.SetAll("own") client.pass(40)
	same(cv("graphicsShadowQuality"), 5, "everything is back") same(cv("graphicsGroundClutter"), 10, "really")
	check(not U.IsOn(), "and nobody samples")
end)

-- A goal the computer cannot reach: the player is told, and the picture is not given away for a few frames.
group("goal", function()
	local L
	local function decide(own, half, light, goal) return U.Decide({ own = { fps = own }, half = { fps = half }, light = { fps = light } }, goal) end
	start({ goal = 120 }) L = ns.L
	same(decide(40, 50, 53, 120), "half", "out of reach: three frames are not worth the lightest look")
	same(decide(40, 46, 60, 120), "light", "a real gain is")
	same(decide(40, 46, 60, 60), "light", "within reach the goal decides")
	client.map = 1454 G.SetAll("auto") client.travel(1454)
	play(500, function() return G.level == "own" and 40 or G.level == "half" and 46 or 60 end)
	local city = ns.db.learned["city:1454"]
	same(city.pick, "light", "does what it can") check(math.abs(U.Short(city) - 60) < 1, "and knows it is not enough")
	local function shown(text) for _, f in ipairs(client.frames) do if f.kind == "FontString" and f.text and f:IsVisible() and f.text:find(text, 1, true) then return true end end end
	ns.Window.Open("graphics") client.pass(1)
	check(shown(L.GOAL_SHORT_OPEN:format(120, 60)), "the page says so and what is left to try")
	U.SetGoal(60) client.pass(1) check(not shown(L.GOAL_SHORT_OPEN:format(120, 60)) and not U.Short(city), "a goal within reach needs no words")
	-- The game's own limit below the goal: nothing is lowered in vain.
	client.setting("maxFPS", 100) U.SetGoal(144) client.travel(1411) play(120, 100)
	same(U.Goal(), 100, "the limit counts") same(ns.db.learned.world.why, "enough", "at the limit all is well") same(G.level, "own", "nothing is lowered")
	client.pass(1) check(shown(L.GOAL_CAPPED:format(144, 100)), "and the page names the limit")
	client.setting("maxFPS", 165)
	for _, write in ipairs(client.writes) do
		check(not write.name:lower():find("renderscale") and not write.name:lower():find("texture"), "never touched: " .. write.name)
	end
	-- Behind a loading screen everything is lowered, so there is nothing left to suggest.
	U.SetGoal(120)
	for _ = 1, 4 do
		client.travel(1411) client.travel(nil, { "Ragefire Chasm", "party", 389 })
		play(120, function() return G.level == "own" and 40 or G.level == "half" and 60 or 63 end)
	end
	client.pass(1)
	same(ns.db.learned["dungeon:389"].pick, "half", "decent picture first") check(shown(L.GOAL_SHORT:format(120, 63)), "the number is the best one measured")
	-- Samples taken under the old limit are dropped when the limit goes up.
	client.setting("maxFPS", 60) client.travel(1454) play(120, 60) client.setting("maxFPS", 165) play(300, 125)
	same(ns.db.learned["city:1454"].why, "enough", "a raised limit is measured anew") same(G.level, "own", "without lowering anything")
	client.travel(1411)
	-- One place chosen by hand.
	U.SetGoal(60) client.pass(1) G.SetPlaceMode("world", "light") client.pass(1) check(shown(L.READY_NOTE_mix), "a choice for one place is mentioned")
end)

group("collector", function()
	start()
	local C = ns.Collector
	client.pass(10)
	same(#C.list, 7, "finds the buttons")
	same(C.CountAtMap(), 0, "and tidies them up from the first minute")
	C.SetOn(false)
	local button = LibDBIcon10_Meterly
	local x, y = button:GetCenter()
	C.SetOn(true)
	same(C.CountAtMap(), 0, "the minimap is clean") same(#C.InDrawer(), 7, "all in the drawer")
	ns.Drawer.Open(true) client.pass(1)
	check(button:IsVisible(), "visible in the drawer")
	for _, entry in ipairs(C.InDrawer()) do
		same(entry.frame:GetFrameStrata(), OverseerDrawer:GetFrameStrata(), "and not behind it")
		check(entry.frame:GetFrameLevel() > entry.frame:GetParent():GetFrameLevel(), "nor behind its cell")
	end
	ns.Drawer.Close() client.pass(1)
	C.SetState(C.InDrawer()[1], "hidden") ns.Drawer.Open(true) client.pass(1)
	local seen = {}
	for _, entry in ipairs(C.list) do if entry.frame:IsVisible() then local cell = entry.frame:GetParent() check(not seen[cell], "one button in a cell") seen[cell] = true end end
	for _, entry in ipairs(C.list) do C.SetState(entry, "drawer") end
	client.pass(1)
	local made = #client.timers client.pass(2)
	check(#client.timers <= made, "an open drawer does not keep rearranging itself")
	local layouts = 0 ns.Listen("BUTTONS", function() layouts = layouts + 1 end) client.pass(2)
	same(layouts, 0, "not even quietly")
	button:Click() same(client.clicked, "Meterly", "and still works")
	-- Addons without a button stand in the same menu.
	local launchers = {}
	for _, f in ipairs(client.frames) do if f.family and f.icon and f:IsVisible() then launchers[f.family.name] = f end end
	check(launchers.Platewright and launchers.Helper1, "addons without a button are there") check(not launchers.Meterly and not launchers.Helper9, "but none twice, and none that cannot be opened")
	do
		-- One with nothing but a settings page: the client opens that only after the fight.
		local open, tries = ns.Owner.Open, 0
		ns.Owner.Open = function() tries = tries + 1 return not ns.InCombat() end
		client.printed = {} client.fight() launchers.Platewright:Click("LeftButton") client.pass(1)
		check(ns.Drawer.IsOpen() and tries == 1 and #client.printed == 1, "refused in a fight, the menu stays") client.peace() client.pass(1)
		same(tries, 2, "and it opens after it") ns.Owner.Open = open
	end
	launchers.Platewright:Click("LeftButton") same(client.clicked, "PlatewrightLeftButton", "a click opens the addon") client.pass(1)
	check(not ns.Drawer.IsOpen(), "and the menu gets out of the way")
	ns.Drawer.Open(true) client.pass(1) launchers.Helper1:Click("LeftButton") check(client.error, "a broken one is reported, nothing else happens")
	client.pass(1) ns.Drawer.Open(true) client.pass(1) launchers.Platewright:Click("RightButton") client.pass(1) check(ns.Window.IsOpen("addons") and ns.AddonsPage.chosen.name == "Platewright", "a right click explains it") ns.Window.Close()
	-- Two buttons: one for all addons, the eye for the window. Without the first the eye does both.
	local bag, eye = OverseerAddonsButton, OverseerMapButton
	check(math.abs(bag:GetCenter() - eye:GetCenter()) + math.abs(select(2, bag:GetCenter()) - select(2, eye:GetCenter())) > 30, "next to each other, not on top")
	bag:Click("LeftButton") client.pass(1) check(ns.Drawer.IsOpen(), "the blocks open the menu") bag:Click("LeftButton") client.pass(1) check(not ns.Drawer.IsOpen(), "and close it")
	bag:Click("RightButton") client.pass(1) check(ns.Window.IsOpen("minimap"), "a right click sets it up") ns.Window.Close() client.pass(1)
	ns.Journal.MarkSeen() eye:Click("LeftButton") client.pass(1) check(ns.Window.IsOpen() and not ns.Drawer.IsOpen(), "the eye opens the window") ns.Window.Close() client.pass(1)
	C.SetOn(false) check(not bag:IsShown(), "nothing gathered, no button for it") C.SetOn(true) check(bag:IsShown(), "back with the gathering")
	ns.MapButton.ShowBag(false) check(not bag:IsShown() and ns.MapButton.Holder() == eye, "the eye takes over")
	-- The red number is explained inside the menu then.
	ns.MapButton.frame:Click("LeftButton") client.pass(1) check(ns.Drawer.IsOpen(), "a click on the eye opens the menu") check(not OverseerDrawer.news:IsShown(), "without news no line about it")
	by("Mapkeeper", function() C_CVar.SetCVar("nameplateMaxDistance", 33) end) client.pass(1)
	check(OverseerDrawer.news:IsShown(), "news show up") OverseerDrawer.news:Click() client.pass(1) check(ns.Window.IsOpen("journal"), "and lead to the page") ns.Window.Close()
	ns.MapButton.ShowBag(true) client.pass(1)
	ns.db.buttons.others = false same(#C.Launchers(), 0, "a switch leaves only the real buttons")
	ns.Drawer.Open(true) client.pass(1)
	C.SetState(C.byFrame[LibDBIcon10_Mapkeeper], "map")
	same(LibDBIcon10_Mapkeeper:GetParent(), Minimap, "one can stay at the minimap")
	C.SetState(C.byFrame[LibDBIcon10_Questline], "hidden")
	check(not LibDBIcon10_Questline:IsVisible(), "one can be hidden")
	C.SetState(C.byFrame[LibDBIcon10_Questline], "front")
	same(C.Menu()[1].name, "LibDBIcon10_Questline", "one can be first")
	C.SetState(C.byFrame[LibDBIcon10_Questline], "drawer") same(#C.Menu(), 0, "and one of many again")
	for _ = 1, 8 do button:SetParent(Minimap) client.pass(0.3) end
	check(C.byFrame[button].lost, "a stubborn button is let go")
	C.SetOn(false)
	same(button:GetParent(), Minimap, "all back")
	local x2, y2 = button:GetCenter()
	check(math.abs(x - x2) < 0.01 and math.abs(y - y2) < 0.01 and button:GetScale() == 1, "exactly where it was")
	check(button:GetFrameStrata() == "MEDIUM" and button:HasFixedFrameStrata() and button:GetFrameLevel() == 8 and button:HasFixedFrameLevel(), "pinned to its layer again")
	ns.Drawer.Close() client.pass(1)
	C.SetOn(true) ns.Drawer.Open() client.pass(3)
	check(not ns.Drawer.IsOpen(), "a drawer opened by hovering closes by itself")
	local once = 0 ns.Listen("BUTTONS", function() once = once + 1 end)
	C.Refresh() same(once, 1, "one look, one change")
	client.fire("PLAYER_LOGOUT") same(button:GetParent(), Minimap, "everybody goes home on the way out")
	C.SetOn(true)
	ns.Drawer.Open(true) client.pass(1) ns.ChangeLanguage("ru") ns.Drawer.Open(true) client.pass(1)
	check(LibDBIcon10_BagLedger:IsVisible(), "survives a change of language")
end)

group("buttons", function()
	start() client.pass(10)
	local C = ns.Collector
	-- Buttons that only show while the mouse is at the minimap.
	local faint = LibDBIcon10_Meterly
	local stopped
	faint.showOnMouseover, faint.fadeOut = true, { Stop = function() stopped = true end }
	faint:SetAlpha(0) ns.Drawer.Open(true) client.pass(1)
	check(stopped and not faint.showOnMouseover and faint:GetAlpha() == 1, "they stay visible in the menu")
	C.SetOn(false) client.pass(1) check(not ns.Drawer.IsOpen(), "without gathering the menu closes")
	check(faint.showOnMouseover and faint:GetAlpha() == 0, "back at the minimap they are as before")
	C.SetOn(true)
	-- Another addon's stand-in belongs to the addon it stands for.
	client.source = "Interface/AddOns/Platewright/Map.lua:3" CreateFrame("Button", "PlatewrightMinimapButton", UIParent)
	client.source = "Interface/AddOns/Mapkeeper/Core.lua:9" local proxy = CreateFrame("Button", "LibDBIcon10_Custom_PlatewrightMinimapButton", Minimap) client.source = nil
	same(ns.Owner.OfFrame(proxy), "Platewright", "a stand-in is recognised") proxy:SetParent(UIParent) proxy:Hide()
	-- Favorites: dragged to the top, sorted there, dragged back.
	C.SetOn(true) ns.db.buttons.others = true ns.Drawer.Open(true) client.pass(1)
	local function drag(from, x, y) from.scripts.OnDragStart(from) client.cx, client.cy = x, y client.pass(0.3) from.scripts.OnDragStop(from) client.pass(0.3) end
	local function top() local names = {} for _, item in ipairs((C.Menu())) do names[#names + 1] = item.name end return table.concat(names, " ") end
	local function spotAt(f) local l, b, w, h = client.rect(f) return l + w / 2, b + h / 2 end
	local function zone() return OverseerDrawer:GetLeft() + 20, OverseerDrawer:GetTop() - 20 end
	local platewright
	for _, f in ipairs(client.frames) do if f.family and f.family.name == "Platewright" and f.icon and f:IsVisible() then platewright = f end end
	check(OverseerDrawer.hint:IsShown(), "an empty top says what it is for")
	drag(LibDBIcon10_Mapkeeper, zone()) same(top(), "LibDBIcon10_Mapkeeper", "a button becomes a favorite") check(not OverseerDrawer.hint:IsShown(), "and takes the place of the hint")
	for _, f in ipairs(client.frames) do if f.family and f.family.name == "Platewright" and f.icon and f:IsVisible() then platewright = f end end
	drag(platewright, OverseerDrawer:GetLeft() + 90, OverseerDrawer:GetTop() - 20) same(top(), "LibDBIcon10_Mapkeeper Platewright", "so does an addon without a button")
	local x, y = spotAt(LibDBIcon10_Mapkeeper) drag(LibDBIcon10_Questline, x - 12, y) same(top(), "LibDBIcon10_Questline LibDBIcon10_Mapkeeper Platewright", "dropped before another one")
	x, y = spotAt(LibDBIcon10_Mapkeeper) drag(LibDBIcon10_Questline, x + 12, y) same(top(), "LibDBIcon10_Mapkeeper LibDBIcon10_Questline Platewright", "sorted")
	x, y = spotAt(LibDBIcon10_Questline) drag(LibDBIcon10_Questline, x, y) same(top(), "LibDBIcon10_Mapkeeper LibDBIcon10_Questline Platewright", "dropped where it was")
	drag(LibDBIcon10_Questline, 5, 5) same(top(), "LibDBIcon10_Mapkeeper LibDBIcon10_Questline Platewright", "dropped far away nothing happens")
	LibDBIcon10_Mapkeeper.scripts.OnDragStart(LibDBIcon10_Mapkeeper) client.pass(3) check(ns.Drawer.IsOpen(), "the menu stays while something is dragged")
	ns.Say("BUTTONS") OverseerDrawer:Hide() LibDBIcon10_Mapkeeper.scripts.OnDragStop(LibDBIcon10_Mapkeeper) ns.Drawer.Open(true) client.pass(1)
	same(top(), "LibDBIcon10_Mapkeeper LibDBIcon10_Questline Platewright", "a menu closed in the middle keeps the order")
	drag(LibDBIcon10_Mapkeeper, OverseerDrawer:GetLeft() + 30, OverseerDrawer:GetTop() - 80) same(top(), "LibDBIcon10_Questline Platewright", "and back to the rest")
	ns.Drawer.Close() client.pass(1)
	C.SetFavorite(C.byFrame[LibDBIcon10_Questline], false) for _, f in ipairs((C.Menu())) do C.SetFavorite(f, false) end same(top(), "", "none left")
	-- With both buttons gone nothing may be locked away.
	local M = ns.MapButton
	M.Show(false) check(C.CountAtMap() == 0 and M.Holder() == OverseerAddonsButton, "one button is enough")
	by("Mapkeeper", function() C_CVar.SetCVar("nameplateMaxDistance", 33) end) client.pass(1)
	ns.Drawer.Open(true) client.pass(1) check(OverseerDrawer.news:IsShown(), "without the eye the menu tells the news") ns.Drawer.Close() client.pass(1)
	M.ShowBag(false) check(C.CountAtMap() == 7 and not C.IsOn(), "without a way in the buttons go back to the minimap")
	C.SetOn(true) check(OverseerAddonsButton:IsShown() and C.CountAtMap() == 0, "gathering brings its button along") M.Show(true)
	-- An addon whose own button is switched off can still be opened.
	client.addons.Meterly.AddonCompartmentFunc, MeterlyOpen = "MeterlyOpen", function() end
	local function launcher() for _, f in ipairs(C.Launchers()) do if f.name == "Meterly" then return true end end end
	check(not launcher(), "one button is enough for an addon") faint:Hide() check(launcher(), "a switched off one is replaced") faint:Show()
	-- Places: a square minimap announced late, a scaled minimap, the edge of the screen.
	local eye, bag = M.frame, OverseerAddonsButton
	local function spot(f) local x, y = f:GetCenter() local s = f:GetEffectiveScale() return x * s, y * s end
	ns.db.map.angle = 225 M.Place() local round = spot(eye)
	GetMinimapShape = function() return "SQUARE" end C.Refresh() check(spot(eye) < round - 10, "the corner of a square minimap") GetMinimapShape = nil
	Minimap:SetScale(1.5) M.Place()
	local mx, my = spot(Minimap)
	eye.scripts.OnDragStart(eye) client.cx, client.cy = mx - 100, my client.pass(0.3)
	local during = spot(eye) M.Place() check(eye:GetParent() == UIParent, "nobody takes it out of the hand") eye.scripts.OnDragStop(eye)
	check(math.abs(spot(eye) - during) < 0.5, "it lands where it was held") Minimap:SetScale(1)
	ns.db.map.x, ns.db.map.y = UIParent:GetWidth() - 10, 300 M.Place()
	check(spot(eye) - spot(bag) > 30, "side by side at the edge of the screen")
end)

-- Every visible text has to stay inside its window and off the other texts.
local function overlaps(root)
	root = root or OverseerWindow
	local bad, texts = {}, {}
	local function walk(f, clip)
		if not f.shown then return end
		if f.clips then clip = f end
		for _, r in ipairs(f.regions) do
			if r.shown and r.kind == "FontString" and (r.text or "") ~= "" then
				local l, b, w, h = client.rect(r)
				if l then
					local inside = true
					if clip then local cl, cb, cw, ch = client.rect(clip) inside = b >= cb and b + h <= cb + ch end
					if inside then
						texts[#texts + 1] = { l, b, l + w, b + h, r.text }
						local fl, fb, fw, fh = client.rect(f)
						if fl and fw > 30 and (l < fl - 1 or l + w > fl + fw + 1 or b < fb - 3 or b + h > fb + fh + 3) then bad[#bad + 1] = "sticks out: " .. r.text end
					end
				end
			end
		end
		for _, c in ipairs(f.children) do walk(c, clip) end
	end
	-- Buttons stay on their card and off each other.
	local function buttons(f)
		local row = {}
		local fl, _, fw = client.rect(f)
		for _, c in ipairs(f.children) do
			if c.shown then
				local l, b, w, h = client.rect(c)
				if c.kind == "Button" and l and type(c.text) == "table" and c.text.text ~= "" and fl then
					-- On a small card a button also needs some air around it.
					local air = fw < 330 and 8 or -1
					if l < fl + air or l + w > fl + fw - air then bad[#bad + 1] = "button sticks out: " .. tostring(c.text.text) end
					for _, o in ipairs(row) do
						if l < o[3] - 1 and o[1] < l + w - 1 and b < o[4] - 1 and o[2] < b + h - 1 then bad[#bad + 1] = "buttons overlap: " .. tostring(c.text.text) .. " / " .. o[5] end
					end
					if h <= 34 and #client.lines(c.text) > 1 then bad[#bad + 1] = "button text wraps: " .. tostring(c.text.text) end
					row[#row + 1] = { l, b, l + w, b + h, tostring(c.text.text) }
				end
				buttons(c)
			end
		end
	end
	walk(root)
	buttons(root)
	for i = 1, #texts do
		for j = i + 1, #texts do
			local a, b = texts[i], texts[j]
			if a[1] < b[3] - 1 and b[1] < a[3] - 1 and a[2] < b[4] - 2 and b[2] < a[4] - 2 then bad[#bad + 1] = "overlap: " .. a[5] .. " / " .. b[5] end
		end
	end
	return bad
end

group("screens", function()
	start()
	for _, lang in ipairs(arg[2] and { arg[2] } or { "en", "de", "fr", "es", "pt", "it", "pl", "uk", "ru" }) do for _, font in ipairs(ns.FontsFor(lang)) do
		start({ lang = lang, fonts = { [lang] = font.id } })
		same(ns.Font().id, font.id, "the chosen font")
		same(OverseerDB.fonts[lang], font.id, "stays chosen")
		client.pass(12)
		by("Platewright", function() C_CVar.SetCVar("nameplateMaxDistance", 41 + #lang) end)
		by("Platewright", function() C_CVar.SetCVar("Sound_MasterVolume", lang) end)
		ScriptErrorsFrame:DisplayMessageInternal("Interface/AddOns/Platewright/Core.lua:214: attempt to index field 'remarkablyLongFieldName' (a nil value) while doing something rather long that takes several lines", 0, "x")
		ns.db.learned.world = { kind = "world", why = "enough", own = { fps = 120, n = 9 } }
		local function look(what, root)
			client.pass(0.6)
			for _, problem in ipairs(overlaps(root)) do check(false, lang .. " " .. font.id .. " " .. what .. " " .. problem) end
			passed = passed + 1
		end
		ns.Version.newest = "10.10.10" ns.Say("VERSION") ns.Window.Open("overview") look("overview")
		ns.Collector.SetOn(true) G.SetAll("auto") look("overview busy")
		for _, why in ipairs({ "enough", "trying", "helps", "useless" }) do ns.db.learned.world.why = why look("overview " .. why) end
		G.rival = "Platewright" ns.Window.Go("graphics") look("rival") G.rival = nil
		for _, id in ipairs({ "auto", "own" }) do G.SetAll(id) look("graphics " .. id) end
		for _, preset in ipairs(G.PRESETS) do G.ApplyPreset(preset) look(preset.id) end
		for _, r in ipairs({ { own = 165, light = 165, gain = 0, capped = true, addons = 1 }, { own = 60, light = 90, gain = 0.5, addons = 1 }, { own = 63, light = 66, gain = 0.05, addons = 12.3 } }) do r.key = P.key U.last = r look("verdict") end
		ns.GraphicsPage.hand = "world" ns.GraphicsPage.Show("hand") look("by hand") ns.GraphicsPage.Show("places") look("places") ns.GraphicsPage.Show("main")
		ns.Window.Go("addons") look("addons")
		for _, family in ipairs({ "Platewright", "Meterly", "Helper4" }) do ns.Window.OpenAddon(family) look(family) A.Set(A.Family(family), false) look("off") end
		ns.Window.Go("journal") look("journal")
		for _, id in ipairs({ "all", "error", "setting", "sound", "chat" }) do ns.JournalPage.filter = id ns.JournalPage.Refresh() look("journal " .. id) end
		ns.Window.Go("minimap") look("minimap") ns.Collector.taken = "Platewright" ns.Collector.SetOn(false) look("minimap off")
		ns.Window.Go("settings") look("settings")
		for _, scale in ipairs({ 0.8, 1.3 }) do ns.db.window.scale = scale ns.Window.Layout() look("settings " .. scale) end ns.db.window.scale = 1 ns.Window.Layout()
		ns.Window.StepAside("show", "Platewright: nameplates with a remarkably long title") look("folded", ns.Window.dock)
		ns.Window.StepAside("trial", ns.L.TEST_RUNNING, 20) look("folded test", ns.Window.dock) ns.Window.Dismiss()
		ns.Collector.SetOn(true) by("Platewright", function() C_CVar.SetCVar("autoLootDefault", #lang + font.name:len()) end)
		for _, names in ipairs({ true, false }) do ns.db.buttons.names = names ns.Drawer.Open(true) ns.Drawer.Layout() look("menu", OverseerDrawer) end ns.Drawer.Close()
		ns.Window.Close() client.pass(1)
		check(not ns.Window.IsOpen(), "closes")
		for _, name in ipairs({ "Meterly", "Platewright", "Helper4" }) do client.addons[name].on = true end
	end end
	-- Clicking everything there is must never raise an error.
	ns.Window.Open("overview")
	for _, id in ipairs({ "overview", "addons", "journal", "graphics", "minimap", "settings" }) do
		for _ = 1, 2 do
			ns.Window.Open(id) client.pass(0.5)
			local all = {}
			local function collect(f) if f.shown then if (f.kind == "Button") and f.scripts.OnClick then all[#all + 1] = f end for _, c in ipairs(f.children) do collect(c) end end end
			collect(OverseerWindow)
			for _, b in ipairs(all) do
				if b:IsVisible() then
					b:Click() client.pass(0.2)
					if OverseerMenu and OverseerMenu:IsVisible() then
						for _, row in ipairs(OverseerMenu.rows) do if row:IsVisible() and row:IsEnabled() then row:Click() break end end
						client.pass(0.3)
					end
					if ns.Pointer.active then ns.Pointer.Stop() end
					if not ns.Window.IsOpen(id) then ns.Window.Open(id) client.pass(0.3) end
				end
			end
			passed = passed + 1
		end
	end
end)

group("pointer", function()
	start()
	local T = ns.Pointer
	ns.db.window.stays = false client.combat = true T.Start() check(not T.active, "not in combat") client.combat = false
	client.source = "Interface/AddOns/Mapkeeper/Core.lua:3"
	local window = CreateFrame("Frame", "MapkeeperWindow", UIParent)
	window:SetSize(300, 200) window:SetPoint("CENTER")
	local inner = CreateFrame("Button", nil, window)
	inner:SetSize(50, 20) inner:SetPoint("CENTER")
	client.source = nil
	client.focus = inner
	T.Start() client.pass(0.5)
	check(T.active, "active")
	client.fire("MODIFIER_STATE_CHANGED", "LCTRL", 1) client.pass(0.5)
	client.focus = WorldFrame client.pass(0.5)
	local hide
	for _, f in ipairs(client.frames) do if f.kind == "Button" and f:IsVisible() and f.text and type(f.text) == "table" and f.text:GetText() == ns.L.HIDE_WINDOW then hide = f end end
	check(hide, "a pinned card offers to hide it") if hide then hide:Click() end
	check(not window:IsShown(), "the whole window goes") check(not T.active, "the tool is put away")
	T.BringBack(T.hidden[1]) check(window:IsShown(), "and comes back")
	-- An unsized root frame holds everything the addon shows.
	client.source = "Interface/AddOns/Mapkeeper/Core.lua:3"
	local root = CreateFrame("Frame", "MapkeeperRoot", UIParent)
	local list, bar = CreateFrame("Frame", nil, root), CreateFrame("Frame", nil, root)
	for i, frame in ipairs({ list, bar }) do frame:SetSize(100, 100) frame:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", 200 * i, 200) end
	client.source = nil
	client.focus = list T.Start() client.pass(0.5) client.fire("MODIFIER_STATE_CHANGED", "LCTRL", 1) client.pass(0.5) client.focus = WorldFrame hide:Click()
	check(not list:IsShown() and bar:IsVisible(), "only the window pointed at is hidden") T.BringBack(T.hidden[1])
	T.Hide(window, "Mapkeeper") client.combat = true
	T.BringBack(T.hidden[1]) same(#T.hidden, 1, "in a fight it waits on the list") client.combat = false client.fire("PLAYER_REGEN_ENABLED")
	check(window:IsShown() and #T.hidden == 0, "and is back after it")
	window.protected = true T.Hide(window, "Mapkeeper") check(window:IsShown(), "protected windows are left alone") window.protected = nil
	client.focus = window T.Start() client.pass(0.3) client.fire("PLAYER_REGEN_DISABLED") check(not T.active, "a fight ends it")
	check(T.ShowAll(A.Family("Mapkeeper")) >= 1, "shows what an addon has on screen")
	client.pass(6)
	same(client.busy(), 0, "then sleeps")

	client.fire("PLAYER_REGEN_ENABLED")
	-- Things that let the mouse through, like a health arc in the middle of the screen.
	client.source = "Interface/AddOns/Mapkeeper/Arc.lua:3"
	local hud = CreateFrame("Frame", "MapkeeperHud", UIParent) hud:SetSize(400, 400) hud:SetPoint("BOTTOMLEFT", 300, 200)
	local arc = hud:CreateTexture() arc:SetSize(40, 300) arc:SetPoint("LEFT")
	client.source = "Interface/AddOns/Questline/Veil.lua:3"
	local veil = CreateFrame("Frame", "QuestlineVeil", UIParent) veil:SetAllPoints() veil:CreateTexture():SetAllPoints()
	client.source = nil
	local function look(x, y) client.focus, client.cx, client.cy = WorldFrame, x, y T.Start() client.pass(1) end
	local function named(name) for _, f in ipairs(client.frames) do if f.kind == "FontString" and f.text == name and f:IsVisible() then return true end end end
	look(320, 400) check(named("Mapkeeper"), "a click-through arc is named")
	client.cx = 600 client.pass(0.5) check(not named("Mapkeeper") and not named("Questline"), "empty places inside it and veils over the whole screen are not")
	client.cx = 320 arc:SetAlpha(0) client.pass(0.5) check(not named("Mapkeeper"), "nor what cannot be seen") arc:SetAlpha(1)
	client.pass(0.5) check(named("Mapkeeper"), "back again")
	-- Frames of the game in the way, and marks on them.
	client.source = "Interface/AddOns/Blizzard_UnitFrame/Unit.lua:3"
	local unit = CreateFrame("Button", "GameUnitFrame", UIParent) unit:SetSize(500, 500) unit:SetPoint("BOTTOMLEFT", 250, 150) unit:SetFrameStrata("HIGH")
	client.focus = unit client.pass(1.5) check(named("Mapkeeper"), "an empty frame of the game is looked through")
	local skin = unit:CreateTexture() skin:SetAllPoints()
	client.pass(1.5) check(not named("Mapkeeper"), "a real one above the arc is not")
	client.source = "Interface/AddOns/Questline/Mark.lua:3" local mark = unit:CreateTexture() mark:SetSize(30, 30) mark:SetPoint("CENTER") client.source = nil
	client.cx, client.cy = 500, 400 client.pass(1.5) check(named("Questline"), "a mark on a frame of the game belongs to its addon")
	client.cx, client.cy = 700, 600 client.pass(1.5) check(not named("Questline"), "the rest of the frame does not")
	unit:Hide() client.focus = WorldFrame
	client.source = "Interface/AddOns/Mapkeeper/Arc.lua:9" local model = CreateFrame("Model", "MapkeeperModel", UIParent) model:SetSize(60, 60) model:SetPoint("BOTTOMLEFT", 900, 500) client.source = nil
	client.cx, client.cy = 930, 530 client.pass(1.5) check(named("Mapkeeper"), "a model is found too")
	client.fire("MODIFIER_STATE_CHANGED", "LCTRL", 1) client.pass(0.5) check(named("Mapkeeper"), "Ctrl keeps it")
	T.Stop() client.pass(3) same(client.busy(), 0, "and the search ends with the pointer")
end)

-- Foreign buttons that misbehave, notices cut short by a fight, damaged saves.
group("keys", function()
	start({ window = { stays = true } })
	local L, POINT = ns.L, "OVERSEER_POINT"
	local function field(label) for _, f in ipairs(client.frames) do if f.kind == "Button" and f:IsVisible() and f.tipTitle == L.BIND_POINT then return (not label or f.text:GetText() == label) and f end end end
	local function button(label) for _, f in ipairs(client.frames) do if f.kind == "Button" and f:IsVisible() and type(f.text) == "table" and f.text:GetText() == label and f.tipTitle ~= L.BIND_POINT then return f end end end
	ns.Window.Open("settings") client.pass(1)
	check(field(L.NO_KEY), "no key at first") check(not client.press("F"), "keys are not taken before the click")
	field():Click() check(field(L.KEY_PRESS), "waits for a key")
	client.press("LSHIFT") check(field(L.KEY_PRESS), "a modifier alone is not a key")
	client.held.SHIFT = true client.press("F") client.held.SHIFT = nil
	same(client.bindings["SHIFT-F"], POINT, "set") same(client.savedBindings, 1, "saved") check(field("SHIFT-F"), "shown") check(not client.press("F"), "the keyboard is free again")
	field():Click() client.press("ESCAPE") same(GetBindingKey(POINT), "SHIFT-F", "Esc keeps the key") check(field("SHIFT-F"), "and ends the wait")
	field():Click() client.press("G") same(select("#", GetBindingKey(POINT)), 1, "one key") same(GetBindingKey(POINT), "G", "the new one")
	-- A key in use.
	field():Click() client.press("W") client.pass(0.5) same(client.bindings.W, "MOVEFORWARD", "asks first")
	button(L.CANCEL):Click() client.pass(0.5) same(client.bindings.W, "MOVEFORWARD", "no means no") same(GetBindingKey(POINT), "G", "the old key stays")
	field():Click() client.press("W") client.pass(0.5) button(L.SAVE):Click() same(client.bindings.W, POINT, "yes takes it") check(not client.bindings.G, "the old one is free")
	field():Click() field():Click("Button4") same(GetBindingKey(POINT), "BUTTON4", "a mouse button")
	-- Leaving the page and fights end the wait.
	field():Click() ns.Window.Go("overview") client.pass(0.5) check(not client.press("F"), "not on another page") ns.Window.Go("settings") client.pass(0.5) check(field("BUTTON4"), "the key is still there")
	field():Click() client.fight() client.pass(0.2) check(not client.press("F"), "not in combat")
	if field() then field():Click() field():Click("RightButton") end same(GetBindingKey(POINT), "BUTTON4", "nothing changes in combat") client.peace() client.pass(0.5)
	if not field() then ns.Window.Open("settings") client.pass(1) end
	field():Click("RightButton") check(not GetBindingKey(POINT) and field(L.NO_KEY), "right click removes it")
end)

group("menu", function()
	start() client.pass(12) ns.Drawer.Close() client.pass(1)
	-- Every icon goes from invisible to visible once and never moves or shrinks on the way.
	for round = 1, 2 do
		ns.Drawer.Open(true)
		local cells, spots, last = {}, {}, {}
		for _, f in ipairs(client.frames) do if f.back and f.label and f.parent == OverseerDrawer and f:IsShown() then cells[#cells + 1] = f end end
		check(#cells > 5, "icons in the menu")
		for i, cell in ipairs(cells) do last[i], spots[i] = cell:GetAlpha(), cell:GetLeft() - OverseerDrawer:GetLeft() same(last[i], 0, "invisible at first") end
		for _ = 1, 40 do
			client.pass(1 / 60, 1 / 60)
			for i, cell in ipairs(cells) do
				local alpha = cell:GetAlpha()
				if alpha < last[i] - 0.001 or cell:GetScale() ~= 1 or math.abs(cell:GetLeft() - OverseerDrawer:GetLeft() - spots[i]) > 0.01 then check(false, "icon " .. i .. " jumps in round " .. round) end
				last[i] = alpha
			end
		end
		for i in ipairs(cells) do same(last[i], 1, "visible in the end") end
		ns.Drawer.Close() client.pass(1)
	end
	ns.db.motion = false ns.Drawer.Open(true) for _, f in ipairs(client.frames) do if f.back and f.label and f.parent == OverseerDrawer and f:IsShown() then same(f:GetAlpha(), 1, "at once without animations") end end
end)

group("version", function()
	client.guild = true
	start() client.instance = nil
	local V, L = ns.Version, ns.L
	local function button() for _, f in ipairs(client.frames) do if f.kind == "Button" and f:IsVisible() and type(f.text) == "table" and f.text:GetText() == L.UPDATE_BUTTON:format(V.newest or "") then return f end end end
	local function toast() for _, f in ipairs(client.frames) do if f.kind == "FontString" and f.text == L.UPDATE_TITLE and f:IsVisible() then return true end end return false end
	same(client.prefix, "Overseer", "listens") client.pass(30)
	same(table.concat(client.sent, ","), "Overseer 1.1.0 GUILD", "one word to the guild, none to a missing group")
	-- What is no version is ignored.
	for _, text in ipairs({ "", "1", "1.1", "9.9.9.9", "100.0.0", "3.1.0", "99.99.99", "1.2.0|cffff0000", "x", client.SECRET }) do client.hear(text) end
	client.hear("1.2.0", "WHISPER") client.hear("1.2.0", "GUILD", "Other") client.hear("1.2.0", client.SECRET)
	check(not V.newest, "nonsense, whispers and other prefixes do not count") client.hear("1.1.0") check(not V.newest, "the same version is no news")
	-- Answers to older copies.
	client.sent = {} client.pass(60) for _ = 1, 20 do client.hear("1.0.0") end client.pass(9) same(#client.sent, 1, "one answer to many") client.hear("1.0.9") client.pass(9) same(#client.sent, 1, "then a rest") client.pass(60) same(#client.sent, 2, "the answer comes later")
	client.pass(60) client.hear("1.0.0") client.hear("1.1.0") client.pass(70) same(#client.sent, 2, "silent if somebody else answered")
	client.sent = {} client.group = "RAID" client.fire("GROUP_JOINED") client.pass(6) same(client.sent[1], "Overseer 1.1.0 RAID", "tells the raid") client.pass(60)
	client.lockdown = true client.hear("1.0.0", "RAID") client.pass(70) same(#client.sent, 1, "silent while the client forbids it") client.lockdown = nil client.group = "INSTANCE_CHAT" client.hear("1.0.0", "INSTANCE_CHAT") client.pass(70) same(client.sent[2], "Overseer 1.1.0 INSTANCE_CHAT", "a group of strangers") client.group = nil
	-- A newer one: not in a fight, once, then only the button.
	client.fight() client.hear("1.10.0") client.pass(1) same(V.newest, "1.10.0", "heard") check(not toast(), "no toast in a fight") client.peace() client.pass(1) check(toast(), "after it")
	client.hear("1.9.0") same(V.newest, "1.10.0", "ten is more than nine")
	client.pass(25) check(not toast(), "goes by itself") client.hear("1.10.0") client.pass(1) check(not toast(), "once for each version")
	ns.Window.Open("overview") client.pass(1) check(button(), "the button stays") button():Click() client.pass(0.5)
	local link for _, f in ipairs(client.frames) do if f.kind == "EditBox" and f:IsVisible() and f:GetText() == "https://example.org/overseer" then link = true end end check(link, "and gives the link") ns.Kit.ResetDialogs()
	client.sent = {} V.SetOn(false) check(not button(), "switched off") client.hear("1.11.0") client.hear("1.0.0") client.pass(70) same(#client.sent, 0, "says nothing") same(V.newest, "1.10.0", "hears nothing")
	V.SetOn(true) check(button(), "and on again") client.pass(2) same(#client.sent, 1, "tells the guild at once")
	local db = OverseerDB client.sent = {} start(db) V, L = ns.Version, ns.L client.hear("1.10.0") client.pass(12) check(not toast(), "the next login does not repeat the toast") ns.Window.Open("overview") client.pass(1) check(button(), "but the button is there")
	client.version = "1.10.0" start(db) V, L = ns.Version, ns.L client.hear("1.10.0") ns.Window.Open("overview") client.pass(1) check(not V.newest and not button(), "gone after the update") client.version, client.guild = nil, nil
end)

group("sturdy", function()
	start()
	-- The greeting survives a fight.
	client.pass(11)
	local function hello() for _, f in ipairs(client.frames) do if f.kind == "FontString" and f.text == ns.L.HELLO and f:IsVisible() then return true end end end
	check(hello(), "the greeting") client.fight() client.pass(0.5) check(not hello(), "leaves for a fight") client.peace() client.pass(0.5) check(hello(), "and returns after it")
	client.pass(40) check(not hello(), "goes away in the end") client.fight() client.peace() client.pass(0.5) check(not hello(), "and stays away")
	local C = ns.Collector
	local button, other = LibDBIcon10_Questline, LibDBIcon10_Meterly
	-- Anchored without a relative frame while it is on the shelf.
	same(button:GetParent(), C.shelf, "on the shelf")
	button:ClearAllPoints() button:SetPoint("TOPLEFT", 10, -10) client.pass(1)
	C.SetOn(false) same(select(2, button:GetPoint(1)), Minimap, "it returns to the minimap, not to the shelf") C.SetOn(true) client.pass(1)
	-- Its addon moves the button while it is in the menu.
	ns.Drawer.Open(true) client.pass(1)
	other:SetPoint("CENTER", Minimap, "CENTER", 33, 44) client.pass(1) check(ns.Drawer.IsOpen() and other:GetParent() ~= Minimap, "it stays in the menu")
	C.SetState(C.byFrame[other], "map") local _, to, _, x, y = other:GetPoint(1)
	check(to == Minimap and x == 33 and y == 44, "and goes back to the new place") C.SetState(C.byFrame[other], "drawer")
	-- A button that raises errors does not stop the others.
	C.SetOn(false)
	local broken = button.SetScale button.SetScale = function() error("no") end
	C.SetOn(true) client.pass(1) check(C.byFrame[button].lost and C.byFrame[other].held, "one that cannot be placed is given up")
	ns.Drawer.Open(true) client.pass(1) check(other:IsVisible(), "the others are there") button.SetScale = broken
	other:SetParent(Minimap) client.pass(0.5) check(other:GetParent() ~= Minimap, "moves are still noticed")
	-- A button made long after the login.
	ns.Drawer.Close() client.pass(1)
	client.source = "Interface/AddOns/Mapkeeper/Late.lua:3"
	local late = CreateFrame("Button", "MapkeeperMinimapButton", Minimap) late:SetSize(31, 31) late:SetPoint("CENTER") late:SetScript("OnClick", function() end) late:SetAlpha(0.7)
	client.source = nil client.pass(1)
	ns.Drawer.Open(true) client.pass(1) check(C.byFrame[late] and late:GetParent() ~= Minimap, "found when the menu opens")
	C.SetOn(false) check(late:GetParent() == Minimap and math.abs(late:GetAlpha() - 0.7) < 0.01, "and put back as it was")
	C.SetOn(true)
	-- One failing job after a fight leaves the others alone.
	client.fight() local done = 0
	ns.AfterCombat("a", function() done = done + 1 end) ns.AfterCombat("b", function() error("no") end) ns.AfterCombat("c", function() done = done + 1 end)
	client.peace() same(done, 2, "the others ran")
	-- The client refuses the last writes: the originals are offered at the next login.
	client.map = 1454 G.SetAll("light") client.travel(1454) client.pass(60)
	local yours, write = G.Own("graphicsGroundClutter"), C_CVar.SetCVar
	client.fight() client.printed = {} ns.GraphicsPage.Test() same(#client.printed, 1, "no test in combat, and it says so") G.SetAll("own")
	C_CVar.SetCVar = function() error("refused") end client.fire("PLAYER_LOGOUT") C_CVar.SetCVar = write client.peace()
	check(cv("graphicsGroundClutter") < yours, "still lowered") same(ns.db.lastOwn and ns.db.lastOwn.graphicsGroundClutter, yours, "but not forgotten")
	-- Damaged saves.
	local nan = 0 / 0
	OverseerCharDB = { hunt = { step = 1 } }
	start({ goal = nan, map = { x = 5, y = "a", angle = nan }, window = { x = nan, y = 3 }, bag = { angle = "x" }, keep = { [3] = "1" }, mute = { [5] = 1 }, sets = { 7, { name = "Raid", on = {} }, { name = "x" } },
		learned = { world = { name = 5, kind = "moon", own = { fps = nan, n = 3 } } }, buttons = { state = { a = "moon", b = "map" } } })
	local db = ns.db
	same(db.goal, 60, "goal") check(not db.map.x and db.map.angle == 200 and not db.window.x and not db.bag.angle, "places on the screen")
	check(next(db.keep) == nil and next(db.mute) == nil and #db.sets == 1, "lists") check(not db.learned.world.name and not db.learned.world.kind and not db.learned.world.own, "learned places")
	check(not db.buttons.state.a and db.buttons.state.b == "map", "buttons") check(not ns.Hunt.State(), "a broken search is dropped")
	for _, id in ipairs({ "overview", "graphics", "minimap", "addons", "settings" }) do ns.Window.Open(id) client.pass(0.5) end
	-- On and off are words for switches only.
	same(J.SettingValue("1", "0"), ns.L.ON, "a switch") same(J.SettingValue("1", "0.5"), "1", "a number")
	OverseerCharDB = nil
end)

-- The window folds away while the player looks at the screen, and comes back only when nothing was chosen.
group("aside", function()
	local W, T
	local function fresh(pointFirst)
		start() W, T = ns.Window, ns.Pointer
		-- The card may be registered for Escape before the window is; both orders have to work.
		if pointFirst then T.Start() client.pass(0.5) T.Stop() end
		W.Open("journal") client.pass(1)
	end
	local function escape() for _, name in ipairs(UISpecialFrames) do local f = _G[name] if f and f:IsShown() then f:Hide() end end client.pass(1) end
	local function docked() return W.dock ~= nil and W.dock:IsShown() end
	for _, pointFirst in ipairs({ true, false }) do
		fresh(pointFirst)
		T.Start() client.pass(1)
		check(T.active and not W.IsOpen() and docked(), "the window folds away") check(W.dock:GetWidth() < 300, "into something small")
		client.focus = W.dock client.pass(0.5) client.focus = nil
		escape() check(not T.active and W.IsOpen("journal") and not docked(), "Escape brings it back to the same page")
	end
	T.Start() client.pass(1) T.Start() client.pass(1) W.dock:Click() client.pass(1)
	check(not T.active and W.IsOpen("journal") and not docked(), "so does the plate, even after a second start")
	T.Start() client.pass(1) T.Toggle() client.pass(1) check(W.IsOpen("journal"), "and the key")
	T.Start() client.pass(1) W.Open("addons") client.pass(1) check(not T.active and not docked() and W.IsOpen("addons"), "opening the window ends the pointing")

	client.source = "Interface/AddOns/Mapkeeper/Core.lua:3"
	local window = CreateFrame("Button", "MapkeeperWindow", UIParent) window:SetSize(300, 200) window:SetPoint("CENTER")
	client.source = nil
	local function press(label) for _, f in ipairs(client.frames) do if f.kind == "Button" and f:IsVisible() and type(f.text) == "table" and f.text:GetText() == label then f:Click() return true end end end
	local function pinned() T.Start() client.focus = window client.pass(0.5) client.fire("MODIFIER_STATE_CHANGED", "LCTRL", 1) client.pass(0.5) end
	pinned() check(press(ns.L.HIDE_WINDOW), "a window can be hidden") client.pass(1) check(not W.IsOpen() and not docked(), "after a choice the screen stays free")
	window:Show() W.Open("journal") client.pass(1)
	pinned() check(press(ns.L.MORE), "more") client.pass(1) check(W.IsOpen("addons"), "leads to the addon")
	pinned() client.fire("MODIFIER_STATE_CHANGED", "LCTRL", 1) client.focus = nil client.pass(0.5) check(T.active and not press(ns.L.MORE), "a second Ctrl goes on pointing") T.Stop(true) client.pass(1)
	-- Its own things can be named, but not hidden behind the back of their settings.
	T.Start() client.focus = ns.MapButton.frame client.pass(0.5) client.fire("MODIFIER_STATE_CHANGED", "LCTRL", 1) client.pass(0.5) check(not press(ns.L.HIDE_WINDOW), "never hides itself") client.focus = nil T.Stop(true) client.pass(1)

	check(ns.db.window.stays, "combat use is on after an install") ns.db.window.stays = false
	check(W.IsOpen(), "open") T.Start() client.pass(1) client.fight() client.pass(1) check(not T.active and not W.IsOpen() and not docked(), "a fight clears the screen") client.peace() client.pass(2) check(not W.IsOpen(), "and nothing pops up after it")
	W.Open("journal") client.pass(1) client.fight() client.pass(1) check(not W.IsOpen(), "the window closes in a fight") client.peace()
	ns.db.window.stays = true W.Open("journal") client.pass(1) client.fight() client.pass(1) check(W.IsOpen(), "or stays when the player wants it")
	T.Start() client.focus = window client.pass(0.5) client.fire("MODIFIER_STATE_CHANGED", "LCTRL", 1) client.pass(0.5) check(T.active and not press(ns.L.HIDE_WINDOW), "points in a fight, but hides nothing")
	client.peace() client.pass(0.5) client.fight() client.pass(0.5) check(T.active, "a new fight does not end it") client.peace() client.pass(0.5) check(press(ns.L.HIDE_WINDOW), "after it the button is back") window:Show()
	W.Open("journal") client.pass(1) client.fight() client.focus = nil T.Start() client.pass(0.5) T.Stop(true) client.pass(1) check(W.IsOpen(), "and the window returns in a fight") client.peace()
	W.Close() client.pass(1) T.Start() client.pass(1) check(not docked(), "without a window there is no plate") T.Stop(true) client.pass(1) check(not W.IsOpen(), "and none appears")
	W.Open("journal") client.pass(1) W.Close() W.Open("journal") client.pass(1) check(W.IsOpen("journal"), "opened again while still fading")
	UIParent:Hide() UIParent:Show() client.pass(1) check(OverseerWindow.ticker, "the figures stay alive after the interface was hidden")

	-- Showing what an addon has on the screen, and testing a place.
	ns.AddonsPage.chosen = A.Family("Mapkeeper") W.Go("addons") client.pass(1) check(press(ns.L.SHOW_ON_SCREEN), "show") client.pass(1)
	check(docked() and not W.IsOpen(), "folded while it is shown") client.pass(4) check(W.IsOpen("addons") and not docked(), "and back")
	W.Go("graphics") client.pass(1) ns.GraphicsPage.Test() client.pass(2) check(G.trial and docked(), "folded during a test")
	client.pass(40) check(not G.trial and W.IsOpen("graphics") and not docked(), "back with the answer")
	W.Close() client.pass(1) ns.GraphicsPage.Test() client.pass(2) check(docked(), "a test from the menu shows how far it is") client.pass(40) check(not W.IsOpen() and not docked(), "and opens nothing")

	-- Size and places.
	W.Open("settings") client.pass(1) ns.db.window.scale = 0.8 W.Layout() local x = OverseerWindow:GetCenter() * OverseerWindow:GetScale() same(OverseerWindow:GetScale(), 0.8, "the chosen size")
	ns.db.window.x, ns.db.window.y = 500, 400 W.Layout() check(math.abs(OverseerWindow:GetCenter() * 0.8 - 500) < 1, "stands where it was put") ns.db.window.scale = 1.3 W.Layout() check(OverseerWindow:GetScale() <= 1.3 and OverseerWindow:GetHeight() * OverseerWindow:GetScale() <= UIParent:GetHeight(), "never larger than the screen")
	ns.Meter.Set("locked", true) ns.Meter.Set("locked", false) same(ns.db.meter.locked, false, "a locked meter can be unlocked")
	check(press(ns.L.PUT_BACK), "one button") same(ns.db.window.x, nil, "puts everything back")
	ns.db.map.badge = "error" ns.Journal.MarkSeen() by("Mapkeeper", function() C_CVar.SetCVar("autoLootDefault", 1) end) client.pass(1) same(ns.Journal.unseen, 0, "only errors count")
	client.fire("ADDON_ACTION_BLOCKED", "Mapkeeper", "CastSpell()") client.pass(1) same(ns.Journal.unseen, 1, "and they do")
	ns.db.map.badge = "never" ns.Journal.MarkSeen() client.fire("ADDON_ACTION_BLOCKED", "Questline", "CastSpell()") same(ns.Journal.unseen, 0, "or nothing at all")
	start({ map = { badge = "x" }, window = { scale = 0 }, meter = { scale = 99 } }) same(ns.db.map.badge, "all", "damaged choices are replaced") same(ns.db.window.scale, 1, "and sizes") same(ns.db.meter.scale, 1, "all of them")
end)

group("verdict", function()
	-- However a test ends, its answer is seen: in the window or as a message.
	for _, case in ipairs({ "page", "panel", "pointer" }) do
		start() client.pass(10)
		local W, told = ns.Window, 0
		local toast = ns.Kit.Toast
		ns.Kit.Toast = function(sign, ...) if sign == "gauge" then told = told + 1 end return toast(sign, ...) end
		W.Open("addons") client.pass(1)
		if case == "pointer" then ns.Pointer.Start() client.pass(1) end
		ns.GraphicsPage.Test() client.pass(3)
		check(W.dock:GetFrameStrata() ~= "DIALOG", "the plate stays below the menu")
		if case == "panel" then GetUIPanel = function(place) return place == "center" and {} or nil end end
		client.pass(30)
		check(not ns.Graphics.trial, "over: " .. case)
		check(case == "page" and W.IsOpen("graphics") or told > 0, "seen: " .. case)
		GetUIPanel, ns.Kit.Toast = nil, toast ns.Pointer.Stop()
	end
end)

-- Everything the player or another addon does by hand while the graphics are lowered.
group("hands", function()
	local GAME = "Blizzard_Settings_Shared"
	local RFC = { "Ragefire Chasm", "party", 389 }
	client.setting("graphicsQuality", 6) client.setting("raidGraphicsQuality", 6)
	-- The real client sets the finer values itself whenever a main one is written.
	local raw = C_CVar.SetCVar
	local function fresh(db, map)
		client.map, client.instance, client.moving, client.combat = map or 1411, nil, false, false
		for name, value in pairs({ graphicsShadowQuality = 5, raidGraphicsShadowQuality = 5, graphicsGroundClutter = 10, shadowTextureSize = 2000, farclip = 10000, graphicsQuality = 6 }) do client.cvars[name:lower()] = tostring(value) end
		C_CVar.SetCVar = function(name, value)
			local r = raw(name, value)
			if name:lower() == "graphicsshadowquality" then client.cvars.shadowtexturesize = tostring(tonumber(value) * 400) client.fire("CVAR_UPDATE", "shadowTextureSize") end
			return r
		end
		start(db)
	end
	local function dungeon() G.SetMode("dungeon", "light") client.travel(nil, RFC) client.pass(10) end
	local function outside() client.travel(1411) client.pass(60) end

	fresh() dungeon()
	same(cv("graphicsShadowQuality"), 0, "lowered") same(cv("shadowTextureSize"), 0, "and the finer ones follow")
	by(GAME, function() C_CVar.SetCVar("graphicsShadowQuality", 3) end) client.pass(5) outside()
	same(cv("graphicsShadowQuality"), 3, "the player's shadows stay") same(cv("shadowTextureSize"), 1200, "and the finer values belong to them")

	fresh() dungeon()
	by(GAME, function() C_CVar.SetCVar("farclip", 5000) end) client.pass(5) outside()
	same(cv("farclip"), 5000, "a finer value set by hand stays")

	-- The slider of the game writes only what differs.
	fresh() dungeon()
	by(GAME, function()
		C_CVar.SetCVar("graphicsQuality", 0)
		for _, setting in ipairs(G.SETTINGS) do
			local name = "graphics" .. setting.id
			local value = math.max(GetGraphicsCVarValueForQualityLevel(name, 0), setting.floor or 0)
			if cv(name) ~= value then C_CVar.SetCVar(name, value) end
		end
	end)
	client.pass(5) outside()
	same(cv("graphicsShadowQuality"), 0, "Low on the slider is a choice for everywhere") same(cv("graphicsGroundClutter"), 1, "for every setting")

	-- The options write the single settings first and the slider last.
	fresh() dungeon()
	by(GAME, function() C_CVar.SetCVar("graphicsShadowQuality", 5) C_CVar.SetCVar("graphicsQuality", 4) end) client.pass(5) outside()
	same(cv("graphicsShadowQuality"), 5, "a single choice next to the slider stays")

	-- "Put it back" returns the player's own value, not the lowered one.
	fresh() dungeon()
	by("Mapkeeper", function() C_CVar.SetCVar("graphicsShadowQuality", 3) end)
	local item = J.List("setting")[1]
	same(item.old, "5", "the journal shows the player's value")
	J.Keep(item) client.pass(60) outside()
	same(cv("graphicsShadowQuality"), 5, "and it comes back") same(G.own, nil, "with nothing left to do")

	-- The game crashed in a lowered place, or the player chose less on the character screen: the player says which.
	for _, answer in ipairs({ true, false }) do
		fresh() G.SetMode("dungeon", "light") client.pass(5) client.fire("PLAYER_LOGOUT")
		local db = OverseerDB
		fresh(db) client.fire("PLAYER_LOGOUT")
		client.cvars.graphicsshadowquality = "0"
		start(db)
		same(cv("graphicsShadowQuality"), 0, "nothing is changed behind the player's back") check(G.lost, "but a question is asked")
		client.pass(8)
		G.AnswerLost(answer) client.pass(20)
		same(cv("graphicsShadowQuality"), answer and 5 or 0, "the answer decides") check(not G.lost, "once")
	end

	-- A fight or other news do not push the question away, and an open one is asked again.
	fresh() G.SetMode("dungeon", "light") client.pass(5) client.fire("PLAYER_LOGOUT")
	local kept = OverseerDB
	client.cvars.graphicsshadowquality = "0" client.cvars.graphicsgroundclutter = "1" start(kept) client.pass(8)
	client.combat = true client.fire("PLAYER_REGEN_DISABLED") client.combat = false client.fire("PLAYER_REGEN_ENABLED") client.pass(8)
	ns.Kit.Toast("gauge", "News", "Something else") client.pass(1)
	check(not U.StartTrial(), "no trial while the question is open")
	by(GAME, function() C_CVar.SetCVar("graphicsShadowQuality", 4) end) client.fire("PLAYER_LOGOUT")
	start(kept) check(G.lost and G.lost.graphicsGroundClutter == 10, "an open question comes again")
	G.AnswerLost(true) client.pass(20) same(cv("graphicsGroundClutter"), 10, "and can still be answered")

	-- By hand never raises, and a rule made later replaces an earlier change.
	fresh() G.SetMode("raid", "custom") G.SetCustom("raid", "ShadowQuality", 3)
	by(GAME, function() C_CVar.SetCVar("raidGraphicsShadowQuality", 1) end) client.pass(1)
	client.travel(nil, { "Molten Core", "raid", 409 })
	same(cv("raidGraphicsShadowQuality"), 1, "by hand is a ceiling, never a raise")
	fresh(nil, 1454) G.SetMode("city", "light") client.pass(60)
	by(GAME, function() C_CVar.SetCVar("graphicsGroundClutter", 7) end) client.pass(5)
	G.SetMode("city", "custom") G.SetCustom("city", "GroundClutter", 3) client.pass(30)
	same(cv("graphicsGroundClutter"), 3, "the newest rule counts")

	-- The game is minimised during the test of a place.
	fresh(nil, 1454) G.SetMode("city", "auto") client.pass(20) client.fps = 100
	check(U.StartTrial(), "a trial") client.pass(1) client.fps = 30 client.pass(25, 1 / 30)
	check(U.last and U.last.away, "is stopped when the game is minimised")
	check(not (ns.db.learned["city:1454"] or {}).light, "and nothing is learned from it")
	client.fps = 100 U.StartTrial() client.pass(9, 1 / 30) client.fps = 30 client.pass(3, 1 / 30) client.fps = 100 for _ = 1, 20 do moveMouse() client.pass(1, 1 / 30) end
	check(U.last.away, "even when the player is back in time")
	client.fps = 30 U.StartTrial() client.pass(25, 1 / 30)
	check(not U.last.away and U.last.own > 0, "a slow computer is measured all the same")
	client.fps = 60

	-- A protected value at login waits for the end of a fight.
	fresh() ns.db.keep.farclip = "10000" client.fire("PLAYER_LOGOUT")
	local db, n = OverseerDB, #client.writes
	client.cvars.farclip = "500" client.combat = true start(db)
	for i = n + 1, #client.writes do check(not client.writes[i].combat, "no write in a fight at login: " .. client.writes[i].name) end
	client.combat = false client.fire("PLAYER_REGEN_ENABLED") client.pass(2)
	same(cv("farclip"), 10000, "then it is put in place")

	-- Damaged saves.
	for _, broken in ipairs({ { learned = { x = 5 } }, { learned = { world = { kind = "world", own = 7, mode = 3 } }, mode = { world = "auto" } }, { mode = { world = "weird" } },
		{ custom = { world = 3 }, mode = { world = "custom" } }, { lastOwn = 5 }, { lastOwn = { graphicsShadowQuality = "x" } }, { keep = { farclip = false } },
		{ learned = { world = { kind = "world", pick = "x", why = "x" } }, mode = { world = "auto" } } }) do
		fresh(broken) client.pass(15)
		for _, name in ipairs({ "overview", "graphics", "addons" }) do ns.Window.Open(name) client.pass(1) end
		play(12) client.fire("PLAYER_LOGOUT") passed = passed + 1
	end
	C_CVar.SetCVar = raw
end)

group("rest", function()
	start()
	client.pass(40) ns.Kit.HideToast() client.pass(2)
	same(client.busy(), 0, "at rest nothing runs on every frame")
	local calls = client.calls
	client.pass(60)
	same(client.calls - calls, 0, "at rest nothing runs at all")
	G.SetAll("auto") client.pass(5) calls = client.calls
	client.pass(60)
	check(client.calls - calls <= 62, "auto: once a second, got " .. client.calls - calls)
	ns.Meter.Show(true) client.pass(1)
	same(client.busy(), 1, "the meter is one frame")
	ns.Meter.Show(false) client.pass(1)
	ns.Window.Open("overview") client.pass(2)
	same(client.busy(), 0, "an open window is still")
	calls = client.calls client.pass(10)
	check(client.calls - calls < 200, "and calm, got " .. client.calls - calls)
	local drawn = 0 local page = ns.Window.pages[1] local refresh = page.Refresh
	page.Refresh = function(...) drawn = drawn + 1 return refresh(...) end
	for i = 1, 60 do by("ChatTailor", function() DEFAULT_CHAT_FRAME:AddMessage("line " .. string.rep("x", i)) end) client.pass(1 / 60) end
	page.Refresh = refresh
	check(drawn <= 7, "a flood of news redraws the page a few times a second, got " .. drawn)
	ns.Window.Close() client.pass(1)
	-- Nothing pops up during a fight.
	ns.Journal.MarkSeen() client.fight()
	client.fire("ADDON_ACTION_BLOCKED", "Mapkeeper", "CastSpell()") client.pass(0.5)
	check(not ns.MapButton.frame.badge:IsShown(), "no number jumps at the player in a fight")
	client.peace() client.pass(0.5) check(ns.MapButton.frame.badge:IsShown(), "it waits for the end")
	ns.db.buttons.gather = false ns.MapButton.frame:Click() check(ns.Window.IsOpen("journal"), "a click explains the number") same(ns.JournalPage.filter, "all", "with everything it counted")
	ns.Window.Close() client.pass(1)
	ns.char.hunt = { step = 1, total = 3, suspects = { "Mapkeeper", "Questline" }, testing = {}, resting = {}, cleared = {} }
	ns.Hunt.Show() client.pass(0.5) client.fight() client.pass(0.5)
	local asking = false for _, f in ipairs(client.frames) do if f.kind == "FontString" and f.text == ns.L.HUNT_ASK and f:IsVisible() then asking = true end end
	check(not asking, "the search does not ask in a fight") client.peace() ns.char.hunt = nil ns.Hunt.Show()
	-- Scrolling, then a shorter list.
	ns.Window.Open("addons") client.pass(0.5)
	local list for _, f in ipairs(client.frames) do if f.ScrollTo and f:IsVisible() then list = f end end
	list:ScrollTo(900) client.pass(0.05) list:SetItems({ A.List()[1] }) client.pass(1)
	check(list.rows[1]:IsShown(), "a shorter list is never blank")
	ns.Window.Close() client.pass(1)
	-- Real cost of one look at the most expensive page, with two hundred addons.
	for i = 1, 170 do client.addon("Extra" .. i, { cost = 0.01, Version = "1" }) end
	A.Build() ns.Window.Open("addons") client.pass(1)
	local t = os.clock() for _ = 1, 100 do ns.AddonsPage.Refresh(true) end
	local ms = (os.clock() - t) * 10
	say(("  addons page with %d addons: %.2f ms a second"):format(#client.addons, ms))
	check(ms < 8, "the addons page is light: " .. ms)
	collectgarbage() local before = collectgarbage("count")
	for _ = 1, 100 do moveMouse() U.Sample() end
	say(("  one auto sample: %.0f bytes"):format((collectgarbage("count") - before) * 10.24))
	client.pass(1) ns.db.motion = false ns.Window.Close() ns.Window.Open("overview")
	same(ns.Kit.Running(), 0, "without animations everything is instant")
end)

groups[only]()
print = say
say(("%s: %d passed, %d failed"):format(only, passed, failed))
os.exit(failed == 0 and 0 or 1)
