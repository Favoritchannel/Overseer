-- Minimal game client mock: frames, anchors, text metrics, timers, events, CVars, addons.
local widths = require("widths")

local client = { now = 1000, timers = {}, frames = {}, events = {}, printed = {}, cvarDefaults = {}, played = {}, cvars = {}, writes = {}, fps = 60, combat = false, reloads = 0, calls = 0 }
_G.client = client
unpack = unpack or table.unpack

------------------------------------------------------------------------------------------ basics

function strsplit(sep, text, max)
	local out, from = {}, 1
	while true do
		local at = text:find(sep, from, true)
		if not at or (max and #out == max - 1) then break end
		out[#out + 1] = text:sub(from, at - 1)
		from = at + #sep
	end
	out[#out + 1] = text:sub(from)
	return unpack(out)
end
function strtrim(s) return (s:gsub("^%s+", ""):gsub("%s+$", "")) end
function wipe(t) for k in pairs(t) do t[k] = nil end return t end
table.wipe = wipe
function print(text) client.printed[#client.printed + 1] = text end
date = os.date
function GetTime() return client.now end
function GetLocale() return client.locale or "enUS" end
function InCombatLockdown() return client.combat end
function UnitFactionGroup() return client.side or "Horde" end
function GetFramerate() return client.fps end
function ReloadUI() client.reloads = client.reloads + 1 end
function PlaySound(id) client.played[#client.played + 1] = id end
function PlaySoundFile(id) client.played[#client.played + 1] = id return true end
function MuteSoundFile(id) client.muted = client.muted or {} client.muted[id] = true end
function UnmuteSoundFile(id) client.muted[id] = nil end
function UnitGUID() return "Player-1-0001" end
function UnitOnTaxi() return client.taxi or false end
function GetUnitSpeed() return client.speed or 0 end
function IsPlayerMoving() return client.moving or false end
function IsResting() return client.resting or false end
function GetCursorPosition() return client.cx or 500, client.cy or 500 end
function GetMouseFoci() return { client.focus } end
function debugprofilestop() return os.clock() * 1000 end
function EnumerateFrames(last)
	local i = last and last.serial or 0
	repeat i = i + 1 until not client.frames[i] or client.frames[i].kind ~= "Texture" and client.frames[i].kind ~= "FontString"
	return client.frames[i]
end
function GetInstanceInfo() local i = client.instance or { "Kalimdor", "none", 1 } return i[1], i[2], 0, "", 0, 0, false, i[3] end
function HideUIPanel() end
function debugstack() return client.stack or "" end
function issecretvalue(v) return v == client.SECRET end
client.SECRET = setmetatable({}, { __eq = nil, __tostring = function() error("secret value touched") end, __concat = function() error("secret value joined") end, __lt = function() error("secret value compared") end })

SOUNDKIT = setmetatable({}, { __index = function() return 856 end })
SlashCmdList, UISpecialFrames = {}, {}
Enum = { UITextureSliceMode = { Stretched = 0, Tiled = 1 }, AddOnProfilerMetric = { SessionAverageTime = 0, RecentAverageTime = 1, CountTimeOver50Ms = 8 } }

function hooksecurefunc(where, name, hook)
	if type(where) == "string" then where, name, hook = _G, where, name end
	local original = where[name]
	assert(type(original) == "function", "no function to hook: " .. tostring(name))
	where[name] = function(...)
		local r = { original(...) }
		hook(...)
		return unpack(r)
	end
end

C_Timer = {}
local function timer(delay, f, loops)
	assert(type(f) == "function", "timer without a function")
	local t = { at = client.now + delay, f = f, every = loops and delay }
	function t:Cancel() self.dead = true end
	client.timers[#client.timers + 1] = t
	return t
end
function C_Timer.After(d, f) timer(d, f) end
function C_Timer.NewTimer(d, f) return timer(d, f) end
function C_Timer.NewTicker(d, f) return timer(d, f, true) end

------------------------------------------------------------------------------------------ settings

local defaults, known = {}, {}
C_CVar = {}
function client.setting(name, value) defaults[#defaults + 1] = { command = name } known[name:lower()] = name client.cvars[name:lower()], client.cvarDefaults[name:lower()] = tostring(value), tostring(value) end
function C_CVar.GetCVar(name) return client.cvars[name:lower()] end
function C_CVar.GetCVarDefault(name) return client.cvarDefaults[name:lower()] end
function C_CVar.SetCVar(name, value)
	assert(known[name:lower()], "unknown setting " .. name)
	client.cvars[name:lower()] = tostring(value)
	client.writes[#client.writes + 1] = { name = name, value = tostring(value), at = client.now, combat = client.combat, loading = client.loading }
	client.fire("CVAR_UPDATE", name, value)
	return true
end
function ConsoleGetAllCommands() return defaults end
function GetGraphicsCVarValueForQualityLevel(cvar, level) return ({ graphicsSSAO = 0, raidGraphicsSSAO = 0, graphicsParticleDensity = 0 })[cvar] or (cvar:find("Shadow") and 0) or 1 end
function GetCurrentGraphicsSetting() return client.instance and client.instance[2] == "raid" and 1 or 0 end
for _, n in ipairs({ "ShadowQuality", "LiquidDetail", "LightMode", "ViewDistance", "EnvironmentDetail", "GroundClutter", "ParticleDensity", "SpellDensity", "SSAO", "DepthEffects", "ComputeEffects" }) do
	local v = ({ ViewDistance = 10, EnvironmentDetail = 10, GroundClutter = 10, LiquidDetail = 3, LightMode = 2, SSAO = 4, DepthEffects = 3, ComputeEffects = 4 })[n] or 5
	client.setting("graphics" .. n, v)
	client.setting("raidGraphics" .. n, v)
end
for n, v in pairs({ RAIDsettingsEnabled = 1, useMaxFPS = 1, maxFPS = 165, useMaxFPSBk = 1, maxFPSBk = 30, shadowMode = 4, shadowTextureSize = 2048, RAIDshadowMode = 4,
	groundEffectDensity = 128, farclip = 10000, nameplateMaxDistance = 60, autoLootDefault = 1, scriptErrors = 1, Sound_MasterVolume = "0.8" }) do client.setting(n, v) end

------------------------------------------------------------------------------------------ addons

C_AddOns = {}
client.addons = {}
function client.addon(name, info)
	info = info or {}
	info.name, info.title = name, info.title or name
	if info.on == nil then info.on = true end
	client.addons[#client.addons + 1] = info
	client.addons[name] = info
end
local function addon(x) return client.addons[x] end
function C_AddOns.GetNumAddOns() return #client.addons end
function C_AddOns.GetAddOnInfo(x) local a = addon(x) return a.name, a.title, a.notes or "" end
function C_AddOns.GetAddOnTitle(x) local a = addon(x) return a and a.title end
function geterrorhandler() return function(e) client.error = e end end
function C_AddOns.IsAddOnLoaded(x) local a = addon(x) return a ~= nil and a.on ~= false end
function C_AddOns.GetAddOnMetadata(x, key) local a = addon(x) return a and a[key] end
function C_AddOns.GetAddOnDependencies(x) assert(addon(x), "no such addon") return unpack(addon(x) and addon(x).needs or {}) end
-- "on" is this character's choice, "alt" the choice of all the other characters (the same unless a test says otherwise).
local function alt(a) if a.alt == nil then return a.on end return a.alt end
function C_AddOns.GetAddOnEnableState(x, who)
	local a = addon(x)
	if not a then return 0 end
	if who then return a.on and 2 or 0 end
	return a.on and alt(a) and 2 or (a.on or alt(a)) and 1 or 0
end
local function switch(x, on, who)
	local a = addon(x)
	if not a then return end
	if who then a.alt = alt(a) else a.alt = on end
	a.on = on
end
function C_AddOns.EnableAddOn(x, who) switch(x, true, who) end
function C_AddOns.DisableAddOn(x, who) switch(x, false, who) end
-- Everything as it was at the last loading of the interface.
function client.saveAddons() for _, a in ipairs(client.addons) do a.saved, a.savedAlt = a.on, a.alt end end
function C_AddOns.ResetAddOns() for _, a in ipairs(client.addons) do if a.saved ~= nil then a.on, a.alt = a.saved, a.savedAlt end end end
C_AddOnProfiler = { IsEnabled = function() return client.profiler ~= false end }
function C_AddOnProfiler.GetAddOnMetric(name, metric) local a = addon(name) if metric == 8 then return a and a.hitches or 0 end if not a then return 0 end local runs = a.saved if runs == nil then runs = a.on end return runs and a.cost or 0 end
function C_AddOnProfiler.GetOverallMetric() local n = 0 for _, a in ipairs(client.addons) do n = n + (a.on and a.cost or 0) end return n end

C_Map = {}
client.maps = { [1454] = { name = "Orgrimmar", parentMapID = 1414 }, [1411] = { name = "Durotar", parentMapID = 1414 }, [1414] = { name = "Kalimdor", parentMapID = 947 }, [1413] = { name = "The Barrens", parentMapID = 1414 } }
client.map = 1411
function C_Map.GetBestMapForUnit() return client.map end
function C_Map.GetMapInfo(id) return client.maps[id] end

------------------------------------------------------------------------------------------ regions

local SIZES = { GameFontNormalHuge = 20, GameFontHighlightHuge = 20, GameFontNormalLarge = 16, GameFontHighlightLarge = 16, GameFontHighlightMedium = 14, GameFontHighlight = 12 }
for name, size in pairs(SIZES) do _G[name] = { name = name, size = size, GetFont = function() return "Fonts\\FRIZQT__.TTF", size, "" end } end

local Region = {}
Region.__index = function(t, k)
	local f = Region[k]
	if f then return f end
end

local function decode(text)
	local out, i = {}, 1
	while i <= #text do
		local c = text:byte(i)
		local n = c < 128 and 1 or c < 224 and 2 or c < 240 and 3 or 4
		local code = c
		if n == 2 then code = (c - 192) * 64 + text:byte(i + 1) - 128
		elseif n == 3 then code = (c - 224) * 4096 + (text:byte(i + 1) - 128) * 64 + text:byte(i + 2) - 128 end
		out[#out + 1] = { code, text:sub(i, i + n - 1) }
		i = i + n
	end
	return out
end

-- Each font has its own table of letters; a letter that is not in it would be an empty box in the game.
local function measure(text, size, font)
	local widths = widths[font or "game"]
	text = text:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
	local w = 0
	for _, ch in ipairs(decode(text)) do
		assert(widths[ch[1]], "the font " .. (font or "game") .. " has no letter for " .. ch[2] .. " in: " .. text)
		w = w + widths[ch[1]] * size
	end
	return w
end

local wrapped = setmetatable({}, { __mode = "k" })
local function lines(fs)
	local text = fs.text or ""
	local width = fs.w and fs.w > 0 and fs.w or nil
	local key = text .. "\1" .. tostring(width) .. "\1" .. fs.size .. (fs.face or "")
	if wrapped[fs] and wrapped[fs].key == key then return wrapped[fs] end
	local out = { key = key }
	local color
	for _, para in ipairs({ strsplit("\n", text) }) do
		local line = ""
		for word in (para .. " "):gmatch("(.-) ") do
			local try = line == "" and word or line .. " " .. word
			if width and line ~= "" and measure(try, fs.size, fs.face) > width then
				out[#out + 1] = line
				line = word
			else
				line = try
			end
		end
		out[#out + 1] = line
	end
	-- Colours that span several lines are repeated for the painter.
	for i, line in ipairs(out) do
		if color then line = color .. line end
		color = nil
		for tag in line:gmatch("|[cr]%x*") do color = tag:sub(1, 2) == "|c" and tag:sub(1, 10) or nil end
		out[i] = line
	end
	wrapped[fs] = out
	return out
end
client.lines = lines

local function new(kind, name, parent)
	local r = setmetatable({ source = client.source, kind = kind, name = name, parent = parent, points = {}, children = {}, regions = {}, scripts = {}, hooks = {}, shown = true, alpha = 1, scale = 1, level = 0 }, Region)
	client.frames[#client.frames + 1] = r
	r.serial = #client.frames
	-- The client keeps the first owner of a name.
	if name and not _G[name] then _G[name] = r end
	return r
end

function Region:GetName() return self.name end
function Region:GetObjectType() return self.kind end
function Region:IsObjectType(k) return self.kind == k or (k == "Button" and self.kind == "CheckButton") end
function Region:GetParent() return self.parent end
function Region:GetSourceLocation() return self.source end
function Region:IsForbidden() return self.forbidden or false end
function Region:IsProtected() return self.protected or false end
local function detach(self)
	if not self.parent then return end
	for i, c in ipairs(self.parent.children) do if c == self then table.remove(self.parent.children, i) break end end
end
function Region:SetParent(p)
	detach(self)
	self.parent = p
	if p then p.children[#p.children + 1] = self if not self.levelPinned then self.level = p.level + 1 end end
end
function Region:GetChildren() return unpack(self.children) end
function Region:GetRegions() return unpack(self.regions) end
function Region:GetNumRegions() return #self.regions end
function Region:GetNumChildren() return #self.children end
function Region:SetSize(w, h) local a, b = self.w, self.h self.w, self.h = w, h if (a ~= w or b ~= h) and self.scripts.OnSizeChanged then self.scripts.OnSizeChanged(self, w, h) end end
function Region:SetWidth(w) self:SetSize(w, self.h) end
function Region:SetHeight(h) self:SetSize(self.w, h) end
function Region:SetScale(s) assert(s > 0, "scale must be above zero") self.scale = s end
function Region:GetScale() return self.scale end
function Region:GetEffectiveScale() local s, p = self.scale, self.parent while p do s = s * p.scale p = p.parent end return s end
function Region:SetAlpha(a) assert(type(a) == "number", "alpha must be a number") self.alpha = math.min(math.max(a, 0), 1) end
function Region:GetAlpha() return self.alpha end
function Region:GetEffectiveAlpha() local a, p = self.alpha, self.parent while p do a = a * p.alpha p = p.parent end return a end
-- Like in the client, a pinned frame ignores a new layer.
function Region:SetFixedFrameStrata(on) self.strataPinned = on end
function Region:HasFixedFrameStrata() return self.strataPinned == true end
function Region:SetFixedFrameLevel(on) self.levelPinned = on end
function Region:HasFixedFrameLevel() return self.levelPinned == true end
function Region:SetFrameStrata(s) if not self.strataPinned then self.strata = s end end
function Region:GetFrameStrata() local r = self while r do if r.strata then return r.strata end r = r.parent end return "MEDIUM" end
function Region:SetFrameLevel(l) if not self.levelPinned then self.level = l end end
function Region:GetFrameLevel() return self.level end
function Region:ClearAllPoints() self.points = {} end
function Region:SetAllPoints(to) self.points = {} self:SetPoint("TOPLEFT", to or self.parent, "TOPLEFT", 0, 0) self:SetPoint("BOTTOMRIGHT", to or self.parent, "BOTTOMRIGHT", 0, 0) end
function Region:SetPoint(point, a, b, c, d)
	local rel, relPoint, x, y = self.parent, point, 0, 0
	if type(a) == "number" then x, y = a, b
	elseif a ~= nil then
		rel = type(a) == "string" and _G[a] or a
		relPoint = point
		if type(b) == "string" then relPoint, x, y = b, c or 0, d or 0 elseif type(b) == "number" then x, y = b, c end
	end
	assert(type(point) == "string" and type(x) == "number" and type(y) == "number", "bad anchor")
	assert(x == x and y == y, "anchor is not a number")
	local entry = { point, rel, relPoint, x, y }
	for i, p in ipairs(self.points) do if p[1] == point then self.points[i] = entry return end end
	self.points[#self.points + 1] = entry
end
function Region:GetPoint(i) local p = self.points[i or 1] if p then return unpack(p) end end
function Region:GetNumPoints() return #self.points end

-- Where a region is on the screen, in units of the unscaled interface: left, bottom, width, height.
local FX = { LEFT = 0, RIGHT = 1, TOPLEFT = 0, BOTTOMLEFT = 0, TOPRIGHT = 1, BOTTOMRIGHT = 1 }
local FY = { TOP = 1, BOTTOM = 0, TOPLEFT = 1, TOPRIGHT = 1, BOTTOMLEFT = 0, BOTTOMRIGHT = 0 }
local depth = 0
local function rect(r)
	if r.fixed then return unpack(r.fixed) end
	if #r.points == 0 then return nil end
	depth = depth + 1
	assert(depth < 60, "anchors go in a circle")
	local s = r:GetEffectiveScale()
	local w, h = r.w and r.w * s, r.h and r.h * s
	if r.kind == "FontString" then
		local all = lines(r)
		if not w or w == 0 then w = 0 for _, l in ipairs(all) do w = math.max(w, measure(l, r.size, r.face) * s) end end
		if not h or h == 0 then h = (#all * r.size + (#all - 1) * (r.spacing or 0)) * s end
	end
	local xs, ys = {}, {}
	for _, p in ipairs(r.points) do
		local l, b, rw, rh = rect(p[2] or UIParent)
		if not l then depth = depth - 1 return nil end
		local fx, fy = FX[p[3]] or 0.5, FY[p[3]] or 0.5
		xs[FX[p[1]] or 0.5] = l + rw * fx + p[4] * s
		ys[FY[p[1]] or 0.5] = b + rh * fy + p[5] * s
	end
	depth = depth - 1
	local function solve(at, size)
		if at[0] and at[1] then return at[0], at[1] - at[0] end
		if not size then return nil end
		if at[0] then return at[0], size end
		if at[1] then return at[1] - size, size end
		return at[0.5] - size / 2, size
	end
	local l, rw = solve(xs, w)
	local b, rh = solve(ys, h)
	if not l or not b then return nil end
	return l, b, rw, rh
end
client.rect = rect
function Region:GetTop() local _, b, _, h = self:GetRect() return b and b + h end
function Region:GetRect() local l, b, w, h = rect(self) if not l then return nil end local s = self:GetEffectiveScale() return l / s, b / s, w / s, h / s end
function Region:GetSize() return self:GetWidth(), self:GetHeight() end
function Region:GetWidth() local _, _, w = self:GetRect() return w or self.w or 0 end
function Region:GetHeight() local _, _, _, h = self:GetRect() return h or self.h or 0 end
function Region:GetLeft() return (self:GetRect()) end
function Region:GetBottom() local _, b = self:GetRect() return b end
function Region:GetCenter() local l, b, w, h = self:GetRect() if l then return l + w / 2, b + h / 2 end end
function Region:IsShown() return self.shown end
function Region:IsVisible() local r = self while r do if not r.shown then return false end r = r.parent end return true end
local function fireDown(self, script)
	if self.scripts[script] then self.scripts[script](self) end
	for _, c in ipairs({ unpack(self.children) }) do if c.shown then fireDown(c, script) end end
end
function Region:Show() if self.shown then return end self.shown = true if self:IsVisible() then fireDown(self, "OnShow") end end
function Region:Hide() if not self.shown then return end local was = self:IsVisible() self.shown = false if was then fireDown(self, "OnHide") end end
function Region:SetShown(on) assert(on == nil or type(on) == "boolean", "SetShown wants true or false") if on then self:Show() else self:Hide() end end

-- frames
function Region:SetScript(e, f) assert(f == nil or type(f) == "function", "script must be a function") self.scripts[e] = f end
function Region:GetScript(e) return self.scripts[e] end
function Region:HookScript(e, f) local old = self.scripts[e] self.scripts[e] = function(...) if old then old(...) end f(...) end end
function Region:RegisterEvent(e) if client.unknownEvent == e then error("unknown event") end client.events[e] = client.events[e] or {} client.events[e][self] = true end
function Region:SetEnabled(on) self.disabled = not on end
function Region:IsEnabled() return not self.disabled end
function Region:EnableMouse(on) self.mouse = on end
function Region:EnableKeyboard(on) self.keyboard = on end
function Region:IsMouseOver() return client.over == self end
function Region:Click(which)
	assert(self:IsVisible(), "clicked something that is not on screen")
	if self.disabled then return end
	if self.scripts.OnMouseDown then self.scripts.OnMouseDown(self, which or "LeftButton") end
	if self.scripts.OnMouseUp then self.scripts.OnMouseUp(self, which or "LeftButton") end
	if self.scripts.OnClick then self.scripts.OnClick(self, which or "LeftButton") end
end
for _, n in ipairs({ "SetToplevel", "SetClampedToScreen", "SetMovable", "RegisterForDrag", "RegisterForClicks", "EnableMouseWheel", "StartMoving", "StopMovingOrSizing",
	"SetAutoFocus", "SetMaxLetters", "SetMultiLine", "SetTextInsets", "ClearFocus", "SetFocus", "HighlightText", "SetDesaturated", "SetWordWrap" }) do Region[n] = function() end end
function Region:SetClipsChildren(on) self.clips = on end
function Region:SetFontObject(f) self.size, self.font, self.face = f.size, f.name, f.face end
function Region:GetFont() return "Fonts\\FRIZQT__.TTF", self.size, "" end
-- Fails like the client does when a file is not there.
function CreateFontFamily(name, members)
	local object = { name = name }
	for _, member in ipairs(members) do
		local own = member.file:match("!Overseer\\(Fonts\\.+)")
		if own then assert(io.open("!Overseer/" .. own:gsub("\\", "/")), "no such font: " .. member.file):close() end
		if member.alphabet == "roman" then object.size, object.face = member.height, widths.files[member.file:match("([^\\]+)$"):lower()] end
	end
	assert(object.face, "a font without a table of letters")
	return setmetatable(object, { __index = Region })
end
function Region:SetScrollChild(child) child:ClearAllPoints() child:SetPoint("TOPLEFT", self, "TOPLEFT") self.clips = true end
function Region:SetVerticalScroll(y) self.scroll = y end
function Region:GetVerticalScroll() return self.scroll or 0 end
function Region:GetVerticalScrollRange() return 0 end

-- textures and text
function Region:CreateTexture(name, layer, _, sub) local t = new("Texture", name, self) t.layer, t.sub = layer or "ARTWORK", sub or 0 self.regions[#self.regions + 1] = t return t end
function Region:CreateFontString(name, layer, font) local t = new("FontString", name, self) t.layer, t.sub = layer or "ARTWORK", 0 t.size, t.font = SIZES[font], font assert(t.size, "unknown font " .. tostring(font)) t.color = { 1, 1, 1, 1 } self.regions[#self.regions + 1] = t return t end
function Region:SetTexture(f)
	local own = type(f) == "string" and f:match("!Overseer\\(Art\\.+)")
	if own then assert(io.open("!Overseer/" .. own:gsub("\\", "/")), "no such picture: " .. f):close() end
	self.file, self.fill = f, nil
end
function Region:GetTexture() return self.file end
function Region:SetAtlas(a) self.file = a end
function Region:SetColorTexture(r, g, b, a) self.file, self.fill = nil, { r, g, b, a or 1 } end
function Region:SetTextureSliceMargins(l, t, r, b) self.slice = { l, t, r, b } end
function Region:SetTextureSliceMode(mode) self.tiled = mode == Enum.UITextureSliceMode.Tiled end
function Region:SetShadowOffset() end
function Region:SetTexCoord(a, b, c, d) self.coords = { a, b, c, d } end
function Region:SetVertexColor(r, g, b, a) assert(type(r) == "number") self.tint = { r, g, b, a or 1 } end
function Region:SetBlendMode(m) self.blend = m end
function Region:SetTextColor(r, g, b, a) assert(type(r) == "number") self.color = { r, g, b, a or 1 } end
function Region:SetShadowColor(r, g, b, a) self.shadow = { r, g, b, a } end
function Region:SetJustifyH(j) self.justify = j end
function Region:SetJustifyV() end
function Region:SetSpacing(n) self.spacing = n end
function Region:SetText(t)
	assert(t ~= client.SECRET, "secret text")
	t = t == nil and "" or tostring(t)
	local changed = self.text ~= t
	self.text = t
	-- The client tells about it a moment later, not at once.
	if changed and self.scripts.OnTextChanged then C_Timer.After(0, function() self.scripts.OnTextChanged(self) end) end
end
function Region:GetText() return self.text or "" end
function Region:GetStringWidth() local w = 0 for _, l in ipairs(lines(self)) do w = math.max(w, measure(l, self.size, self.face)) end return w end
function Region:GetStringHeight() local n = #lines(self) return n * self.size + (n - 1) * (self.spacing or 0) end

function CreateFrame(kind, name, parent)
	local f = new(kind, name, nil)
	f.source = client.source
	if parent then parent.children[#parent.children + 1] = f f.parent = parent f.level = parent.level + 1 end
	if kind == "EditBox" then f.size, f.font = 12, "GameFontHighlight" end
	return f
end

client.width, client.height = 1365, 768
UIParent = new("Frame", "UIParent")
UIParent.fixed = { 0, 0, client.width, client.height }
WorldFrame = new("Frame", "WorldFrame")
WorldFrame.fixed = UIParent.fixed
Minimap = CreateFrame("Frame", "Minimap", UIParent)
Minimap:SetSize(140, 140)
Minimap:SetPoint("TOPRIGHT", -20, -30)
MinimapBackdrop = CreateFrame("Frame", "MinimapBackdrop", Minimap)
MinimapCluster = CreateFrame("Frame", "MinimapCluster", UIParent)
GameTooltip = CreateFrame("Frame", "GameTooltip", UIParent)
GameTooltip.lineCount = 0
function GameTooltip:NumLines() return self.lineCount end
function GameTooltip:AddLine() self.lineCount = self.lineCount + 1 end
function GameTooltip:AddDoubleLine() self.lineCount = self.lineCount + 1 end
GameTooltip:Hide()
DEFAULT_CHAT_FRAME = CreateFrame("Frame", nil, UIParent)
function DEFAULT_CHAT_FRAME:AddMessage() end
ScriptErrorsFrame = CreateFrame("Frame", "ScriptErrorsFrame", UIParent)
ScriptErrorsFrame:Hide()
function ScriptErrorsFrame:DisplayMessageInternal() end
EventRegistry = { list = {} }
function EventRegistry:RegisterCallback(e, f) self.list[e] = f end

SettingsPanel = CreateFrame("Frame", "SettingsPanel", UIParent)
SettingsPanel:Hide()
client.options = {}
function SettingsPanel:GetLayout() return { AddInitializer = function(_, i) client.options[#client.options + 1] = i end } end
Settings = {}
function Settings.RegisterVerticalLayoutCategory(name) return { GetID = function() return name end, GetName = function() return name end } end
function Settings.RegisterAddOnCategory() end
function Settings.OpenToCategory() end
function CreateSettingsButtonInitializer(name, text, click, tip, tags) assert(name and text and click and tags ~= nil) return { name = name, click = click } end

------------------------------------------------------------------------------------------ running

function client.fire(event, ...)
	local who = {}
	for f in pairs(client.events[event] or {}) do who[#who + 1] = f end
	for _, f in ipairs(who) do f.scripts.OnEvent(f, event, ...) end
end

-- Frames that are being asked something on every single picture. At rest there must be none.
function client.busy()
	local n = 0
	for _, f in ipairs(client.frames) do if f.scripts.OnUpdate and f:IsVisible() then n = n + 1 end end
	return n
end

function client.pass(seconds, step)
	step = step or 1 / client.fps
	local stop = client.now + seconds
	while client.now < stop - 1e-9 do
		client.now = client.now + step
		for i = 1, #client.frames do
			local f = client.frames[i]
			if f.scripts.OnUpdate and f:IsVisible() then
				client.calls = client.calls + 1
				f.scripts.OnUpdate(f, step)
			end
		end
		local due = {}
		for i = #client.timers, 1, -1 do
			local t = client.timers[i]
			if t.dead then table.remove(client.timers, i) elseif t.at <= client.now then
				table.insert(due, 1, t)
				if t.every then t.at = client.now + t.every else table.remove(client.timers, i) end
			end
		end
		table.sort(due, function(a, b) return a.at < b.at end)
		for _, t in ipairs(due) do if not t.dead then client.calls = client.calls + 1 t.f() end end
	end
end

-- Each load is a new session: nothing of the last one goes on hearing the client.
function client.load(folder)
	client.events, client.timers = {}, {}
	local ns = {}
	client.addon("!Overseer", { title = "Overseer", Version = client.version or "1.1.0", ["X-Website"] = "https://example.org/overseer", IconTexture = "Interface\\Icons\\INV_Misc_Eye_01", cost = 0.01 })
	for line in io.lines(folder .. "/!Overseer.toc") do
		line = line:gsub("%s+$", "")
		if line ~= "" and line:sub(1, 1) ~= "#" then
			local chunk = assert(loadfile(folder .. "/" .. line:gsub("\\", "/")))
			client.source = "Interface/AddOns/!Overseer/" .. line
			chunk("!Overseer", ns)
		end
	end
	client.ns = ns
	return ns
end

function client.login()
	client.saveAddons()
	client.fire("ADDON_LOADED", "!Overseer")
	client.fire("VARIABLES_LOADED")
	client.fire("PLAYER_LOGIN")
	client.loading = true
	client.fire("PLAYER_ENTERING_WORLD", true, false)
	client.loading = false
	client.fire("LOADING_SCREEN_DISABLED")
	client.source = nil
end

-- Moves to another place the way the game does it: with a loading screen or on foot.
function client.travel(map, instance)
	client.loading = true
	client.fire("LOADING_SCREEN_ENABLED")
	client.map, client.instance = map, instance
	client.fire("PLAYER_ENTERING_WORLD", false, false)
	client.loading = false
	client.fire("LOADING_SCREEN_DISABLED")
end
-- The client announces a fight first and locks things down a moment later.
function client.fight() client.fire("PLAYER_REGEN_DISABLED") client.combat = true end
function client.peace() client.combat = false client.fire("PLAYER_REGEN_ENABLED") end
function client.walk(map, resting)
	client.map, client.resting = map, resting
	client.fire("ZONE_CHANGED_NEW_AREA")
end

-- Guild, group and the hidden addon channel
LE_PARTY_CATEGORY_INSTANCE = 2
client.sent = {}
function IsInGuild() return client.guild end
function IsInRaid() return client.group == "RAID" end
function IsInGroup(category) if category == LE_PARTY_CATEGORY_INSTANCE then return client.group == "INSTANCE_CHAT" end return client.group ~= nil end
C_ChatInfo = {}
function C_ChatInfo.RegisterAddonMessagePrefix(prefix) client.prefix = prefix return 0 end
function C_ChatInfo.InChatMessagingLockdown() return client.lockdown or false end
function C_ChatInfo.SendAddonMessage(prefix, text, channel) client.sent[#client.sent + 1] = prefix .. " " .. text .. " " .. channel return 0 end
function client.hear(text, channel, prefix) client.fire("CHAT_MSG_ADDON", prefix or "Overseer", text, channel or "GUILD", "Someone-Realm") end

-- Key bindings
client.bindings = { W = "MOVEFORWARD" }
client.held = {}
BINDING_NAME_MOVEFORWARD = "Move Forward"
function GetBindingKey(action) local keys = {} for key, what in pairs(client.bindings) do if what == action then keys[#keys + 1] = key end end table.sort(keys) return unpack(keys) end
function GetBindingAction(key) return client.bindings[key] or "" end
function GetBindingText(key) return key end
function GetBindingName(action) return _G["BINDING_NAME_" .. action] or action end
function SetBinding(key, action) assert(not client.combat, "keys are locked in combat") if key == "BUTTON1" then return false end client.bindings[key] = action return true end
function GetCurrentBindingSet() return 1 end
function SaveBindings(set) client.savedBindings = set end
function GetConvertedKeyOrButton(key) return ({ LeftButton = "BUTTON1", RightButton = "BUTTON2", MiddleButton = "BUTTON3", Button4 = "BUTTON4" })[key] or key end
function IsKeyPressIgnoredForBinding(key) return key:find("^[LR]SHIFT$") or key:find("^[LR]CTRL$") or key:find("^[LR]ALT$") or key == "UNKNOWN" end
function CreateKeyChordStringUsingMetaKeyState(key) return (client.held.SHIFT and "SHIFT-" or "") .. key end
function client.press(key)
	for _, f in ipairs(client.frames) do if f.keyboard and f.scripts.OnKeyDown and f:IsVisible() then f.scripts.OnKeyDown(f, key) return true end end
end

return client
