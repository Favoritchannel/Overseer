-- Opens every screen and writes it down for the painter: lua screens.lua language output_folder
package.path = "tests/?.lua;" .. package.path
local client = require("client")
require("world")(client)
local dump = require("dump")
local language, out = arg[1], arg[2]
client.map = 1454
client.fps = 63
local ns = client.load("!Overseer")
OverseerDB = { lang = language, goal = 90, fonts = { [language] = arg[3] } }
client.login()
client.pass(3)
local function shot(name) client.pass(0.7) dump(client, out .. "/" .. language .. "_" .. name .. ".json") end
client.pass(8)
shot("hello")
ns.Kit.HideToast()
client.pass(1)
ns.Window.Open("overview") shot("overview")

local function from(addon, f) client.stack = "[Interface/AddOns/" .. addon .. "/Core.lua]:12: in function" f() client.stack = nil end
from("Platewright", function() C_CVar.SetCVar("nameplateMaxDistance", 41) end)
from("Meterly", function() C_CVar.SetCVar("autoLootDefault", 0) PlaySoundFile("Interface\\AddOns\\Meterly\\Sounds\\TimerWarning.ogg") end)
from("ChatTailor", function() DEFAULT_CHAT_FRAME:AddMessage("Chat Tailor 2.4.1 loaded, type /ct for the options") end)
ScriptErrorsFrame:DisplayMessageInternal("Interface/AddOns/BagLedger/Core.lua:214: attempt to index field 'slot' (a nil value)", 0, "[Interface/AddOns/BagLedger/Core.lua]:214: in function 'Update'")
client.pass(1)
ns.db.buttons.gather = true ns.Collector.Apply()
shot("overview2")
ns.Window.Go("addons") ns.AddonsPage.chosen = ns.Addons.Family("Meterly") ns.AddonsPage.sort = "cost" ns.AddonsPage.Refresh()
shot("addons")
ns.Addons.Set(ns.Addons.Family("Platewright"), false) ns.AddonsPage.chosen = ns.Addons.Family("Platewright") ns.AddonsPage.Refresh() shot("addons2")
ns.Window.Go("journal") shot("journal")
ns.Window.Go("graphics") shot("graphics")
ns.Graphics.SetAll("auto") ns.db.mode.raid = "custom" ns.db.learned["city:1454"] = { kind = "city", name = "Orgrimmar", own = { fps = 63, n = 60 }, half = { fps = 66, n = 60 }, light = { fps = 68, n = 60 }, why = "useless", pick = "own" }
ns.db.learned.world = { kind = "world", own = { fps = 142, n = 60 }, why = "enough", pick = "own" }
ns.Auto.last = { key = "city:1454", name = "Orgrimmar", own = 63, light = 68, gain = 0.08, addons = 3.4 }
ns.GraphicsPage.Refresh() shot("graphics2")
-- A goal out of reach, right after a test that shows it.
do
	local learned, mode = ns.db.learned[ns.Places.key], ns.db.mode.city
	ns.db.mode.city, ns.db.learned[ns.Places.key] = "auto", { kind = "city", name = ns.Places.name, own = { fps = 41, n = 60 }, light = { fps = 57, n = 60 }, pick = "light", why = "helps" }
	ns.Auto.last = { key = ns.Places.key, own = 41, light = 57, gain = 0.39, addons = 2, open = true }
	ns.GraphicsPage.Refresh() shot("graphics_short")
	ns.Auto.last = { key = ns.Places.key, own = 57, light = 58, gain = 0.02, addons = 2, open = true }
	ns.GraphicsPage.Refresh() shot("graphics_useless")
	ns.db.mode.city, ns.db.learned[ns.Places.key], ns.Auto.last = mode, learned, nil
end
for _, id in ipairs({ "hand", "places" }) do
	ns.GraphicsPage.hand = "raid" ns.GraphicsPage.Show(id) shot("graphics_" .. id)
end
ns.GraphicsPage.Show("main")
ns.Window.Go("minimap") shot("minimap")
ns.Window.Go("settings") shot("settings")
ns.Window.StepAside("point", ns.L.POINT_START) client.pass(0.12) dump(client, out .. "/" .. language .. "_folding.json") shot("folded") ns.Window.Dismiss()
ns.Window.Close() client.pass(1)
ns.Drawer.Open(true) shot("drawer")
do
	local C, _, rest = ns.Collector, ns.Collector.Menu()
	for i = 2, 5 do C.SetFavorite(rest[i], true) end shot("drawer_favorites")
	rest = select(2, C.Menu())
	client.cx, client.cy = OverseerDrawer:GetLeft() + 80, OverseerDrawer:GetTop() - 24 ns.Drawer.Lift(rest[1], rest[1].frame) shot("drawer_drag") ns.Drawer.Drop()
	wipe(ns.db.buttons.favorites) ns.Drawer.Layout()
end
ns.db.buttons.names = true ns.Drawer.Layout() shot("drawer_names") ns.Drawer.Close()
ns.Meter.Show(true)
for i = 1, 70 do client.fps = 60 + (i * 7) % 23 if i == 40 then ns.Say("MARK", "light") end client.pass(1) end
client.focus = LibDBIcon10_Meterly
ns.db.buttons.gather = false ns.Collector.Apply()
ns.Pointer.Start() client.pass(0.3) shot("point")
client.fire("MODIFIER_STATE_CHANGED", "LCTRL", 1) shot("point_pinned") ns.Pointer.Stop()
ns.Hunt.Start() ns.Hunt.Show() shot("hunt")
ns.Kit.Ask(ns.L.HUNT, ns.L.HUNT_TEXT:format(ns.Count(32, "ADDONS_"), 5), ns.L.HUNT_GO, function() end) shot("ask")
