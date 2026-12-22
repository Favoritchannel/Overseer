local _, ns = ...

-- Shared widgets and styling.
local K = {}
ns.Kit = K

local ART = "Interface\\AddOns\\!Overseer\\Art\\"
K.GOLD = { 1, 0.82, 0.30 }
K.WHITE = { 1, 0.97, 0.92 }
K.SOFT = { 0.80, 0.73, 0.64 }
K.FAINT = { 0.60, 0.54, 0.47 }
K.GOOD = { 0.45, 0.86, 0.42 }
K.WARN = { 1, 0.70, 0.22 }
K.BAD = { 1, 0.42, 0.32 }

----------------------------------------------------------------------------------------------------
-- Animations. A single OnUpdate frame that hides itself when idle. Disabled below SLOW fps.
----------------------------------------------------------------------------------------------------

local SLOW = 25
local running = {}
local driver = CreateFrame("Frame")
driver:Hide()

local function easeOut(t)
	t = 1 - t
	return 1 - t * t * t
end

local function easeBack(t)
	t = t - 1
	return 1 + t * t * (2.2 * t + 1.2)
end
K.easeBack = easeBack

driver:SetScript("OnUpdate", function(_, elapsed)
	if elapsed > 0.05 then elapsed = 0.05 end
	for i = #running, 1, -1 do
		local tween = running[i]
		if tween then
			tween.at = tween.at + elapsed
			if tween.at >= tween.length then
				table.remove(running, i)
				tween.owner[tween.key] = nil
				tween.apply(1)
				if tween.done then tween.done() end
			elseif tween.at > 0 then
				tween.apply(tween.ease(tween.at / tween.length))
			end
		end
	end
	if #running == 0 then driver:Hide() end
end)

function K.Moves()
	return ns.db.motion and (GetFramerate() or 60) >= SLOW
end

local function stop(owner, key)
	local old = owner["motion_" .. key]
	if not old then return end
	for i = #running, 1, -1 do
		if running[i] == old then table.remove(running, i) end
	end
	owner["motion_" .. key] = nil
end

-- apply receives 0..1. Same owner and key replaces a running animation.
function K.Animate(owner, key, length, apply, options)
	stop(owner, key)
	key = "motion_" .. key
	options = options or {}
	if not K.Moves() then
		apply(1)
		if options.done then options.done() end
		return
	end
	local tween = { owner = owner, key = key, length = length, apply = apply, at = -(options.delay or 0),
		ease = options.ease or easeOut, done = options.done }
	owner[key] = tween
	running[#running + 1] = tween
	driver:Show()
end

function K.Running() return #running end

-- Animates from the current value.
function K.Glide(owner, key, to, length, set, options)
	local from = owner["at_" .. key]
	if from == nil or from == to then
		stop(owner, key)
		owner["at_" .. key] = to
		set(to)
		return
	end
	K.Animate(owner, key, length, function(t)
		local value = from + (to - from) * t
		owner["at_" .. key] = value
		set(value)
	end, options)
end

function K.FadeIn(frame, length, delay)
	frame:SetAlpha(0)
	frame:Show()
	K.Animate(frame, "fade", length or 0.18, function(t) frame:SetAlpha(t) end, { delay = delay })
end

function K.FadeOut(frame, length)
	if not frame:IsShown() then return end
	local from = frame:GetAlpha()
	K.Animate(frame, "fade", length or 0.12, function(t) frame:SetAlpha(from * (1 - t)) end, {
		done = function()
			frame:Hide()
			frame:SetAlpha(1)
		end,
	})
end

-- UISpecialFrames works with global names. After a rebuild the new frame takes over the name.
function K.CloseOnEscape(name, frame)
	_G[name] = frame
	for _, known in ipairs(UISpecialFrames) do
		if known == name then return end
	end
	table.insert(UISpecialFrames, name)
end

----------------------------------------------------------------------------------------------------
-- Textures
----------------------------------------------------------------------------------------------------

-- Nine-slice margins in texture pixels: one number or { left, top, right, bottom }. Art is drawn at 2x. The center
-- is tiled to keep the leather grain.
local SLICES = {
	window = 68, tip = 18, card = 16, card_hot = 18, field = 18, button = 16, button_red = 16,
	nav = { 22, 22, 100, 22 }, pill = 14, box = 12, thumb = 8, badge = 10, row = 2, bar = 2,
}
local TILED = Enum.UITextureSliceMode and Enum.UITextureSliceMode.Tiled

function K.Surface(parent, name, layer, level, inset)
	local slice = SLICES[name]
	local t = parent:CreateTexture(nil, layer or "BACKGROUND", nil, level or 0)
	t:SetTexture(ART .. name .. ".png")
	if type(slice) == "table" then t:SetTextureSliceMargins(unpack(slice)) else t:SetTextureSliceMargins(slice, slice, slice, slice) end
	-- "row" is a flat color. Stretching it takes far fewer quads than tiling.
	if TILED and name ~= "row" then t:SetTextureSliceMode(TILED) end
	t:SetScale(0.5)
	inset = (inset or 0) * 2
	t:SetPoint("TOPLEFT", parent, "TOPLEFT", inset, -inset)
	t:SetPoint("BOTTOMRIGHT", parent, "BOTTOMRIGHT", -inset, inset)
	return t
end

function K.Art(texture, name)
	texture:SetTexCoord(0, 1, 0, 1)
	texture:SetTexture(ART .. name .. ".png")
end

-- Icon name -> game icon. "eye" is our own texture.
local ICONS = {
	tower = "INV_Misc_Spyglass_03", blocks = "INV_Box_01", cog = "Trade_Engineering", scroll = "INV_Scroll_03", crystal = "INV_Enchant_ShardPrismaticLarge",
	compass = "INV_Misc_Map02", lens = "Ability_Hunter_MasterMarksman", gauge = "Spell_Holy_BorrowedTime", target = "Ability_Hunter_SniperShot",
	gear = "INV_Misc_Gear_01", hills = "Achievement_Zone_Mulgore_01", castle = "INV_BannerPVP_02",
	portal = "Spell_Arcane_PortalIronForge", skull = "INV_Misc_Head_Dragon_01", swords = "Achievement_BG_winWSG",
	bell = "INV_Misc_Bell_01", padlock = "INV_Misc_Key_14", alarm = "INV_Misc_Bomb_05", bubble = "Ability_Warrior_RallyingCry",
}

function K.SetIcon(texture, name)
	if name == "eye" then
		K.Art(texture, "eye")
	else
		-- Faction banner for capitals.
		local file = name == "castle" and UnitFactionGroup("player") == "Horde" and "INV_BannerPVP_01" or ICONS[name]
		texture:SetTexture("Interface\\Icons\\" .. file)
		texture:SetTexCoord(0.08, 0.92, 0.08, 0.92)
	end
end

-- Icon with a border; the border extends slightly beyond size.
function K.Icon(parent, name, size)
	local t = parent:CreateTexture(nil, "ARTWORK", nil, 1)
	t:SetSize(size, size)
	if name then K.SetIcon(t, name) end
	t.slot = parent:CreateTexture(nil, "ARTWORK", nil, 2)
	K.Art(t.slot, "slot")
	local rim = size * 0.065
	t.slot:SetPoint("TOPLEFT", t, "TOPLEFT", -rim, rim)
	t.slot:SetPoint("BOTTOMRIGHT", t, "BOTTOMRIGHT", rim, -rim)
	return t
end

function K.Sign(parent, name, size, color)
	local t = parent:CreateTexture(nil, "OVERLAY")
	t:SetSize(size, size)
	K.Art(t, "sign_" .. name)
	t:SetVertexColor(unpack(color or K.SOFT))
	return t
end

function K.Line(parent, alpha)
	local t = parent:CreateTexture(nil, "ARTWORK")
	t:SetHeight(1.5)
	K.Art(t, "line")
	t:SetVertexColor(1, 0.80, 0.45, alpha or 0.35)
	return t
end

----------------------------------------------------------------------------------------------------
-- Text
----------------------------------------------------------------------------------------------------

local STYLES = {
	title = { "GameFontNormalHuge", K.GOLD }, head = { "GameFontNormalLarge", K.GOLD }, big = { "GameFontHighlightLarge", K.WHITE },
	body = { "GameFontHighlightMedium", K.WHITE }, soft = { "GameFontHighlight", K.SOFT }, plain = { "GameFontHighlight", K.WHITE },
	huge = { "GameFontHighlightHuge", K.WHITE }, name = { "GameFontHighlightMedium", K.GOLD },
}

-- cyrillic: separate file for Cyrillic. scale: compensates for different x-heights. lacks: languages the font has
-- no glyphs for. titles: headings only, body text uses the game font.
local OWN = "Interface\\AddOns\\!Overseer\\Fonts\\"
ns.FONTS = {
	{ id = "game", name = "Friz Quadrata", lacks = { pl = true } },
	{ id = "nimrod", name = "Nimrod", file = "Fonts\\NIM_____.ttf", scale = 0.94 },
	{ id = "arial", name = "Arial Narrow", file = "Fonts\\ARIALN.TTF", scale = 1.04 },
	{ id = "morpheus", name = "Morpheus", file = "Fonts\\MORPHEUS.TTF", cyrillic = "Fonts\\MORPHEUS_CYR.TTF", scale = 1, titles = true, lacks = { pl = true, uk = true } },
	{ id = "philosopher", name = "Philosopher", file = OWN .. "Philosopher-Regular.ttf", scale = 1.04, lacks = { pl = true } },
	{ id = "ptsans", name = "PT Sans", file = OWN .. "PT_Sans-Web-Regular.ttf", scale = 0.98 },
}

-- Falls back to the game font, or to the first one with the required glyphs.
function ns.FontsFor(lang)
	local fit = {}
	for _, font in ipairs(ns.FONTS) do
		if not (font.lacks and font.lacks[lang]) then fit[#fit + 1] = font end
	end
	return fit
end

function ns.Font()
	local fit = ns.FontsFor(ns.lang)
	for _, font in ipairs(fit) do
		if font.id == ns.db.fonts[ns.lang] then return font end
	end
	return fit[1]
end

-- Addon titles can be in any script, so the game fonts stay as a fallback.
local made = {}
local HEADINGS = { [STYLES.title] = true, [STYLES.head] = true, [STYLES.name] = true }
local function fontObject(base, sample, look)
	local font = sample or ns.Font()
	if not font.file or (font.titles and not sample and not HEADINGS[look]) then return _G[base] end
	local key = "OverseerFont_" .. font.id .. "_" .. base
	if made[key] == nil then
		local _, size = _G[base]:GetFont()
		size = math.floor(size * font.scale + 0.5)
		local members = {}
		for alphabet, file in pairs({ roman = font.file, russian = font.cyrillic or font.file, korean = "Fonts\\2002.TTF",
			simplifiedchinese = "Fonts\\ARKai_T.ttf", traditionalchinese = "Fonts\\blei00d.TTF" }) do
			members[#members + 1] = { alphabet = alphabet, file = file, height = size, flags = "" }
		end
		local ok, object = pcall(CreateFontFamily, key, members)
		made[key] = ok and object or false
	end
	return made[key] or _G[base]
end

local function useFont(object, base, font, look)
	object:SetFontObject(fontObject(base, font, look))
	object:SetShadowOffset(1, -1)
	object:SetShadowColor(0, 0, 0, 1)
end

-- Wraps, never truncates. Pass a width wherever the text can be long.
function K.Text(parent, style, text, width)
	local look = STYLES[style]
	local t = parent:CreateFontString(nil, "OVERLAY", look[1])
	useFont(t, look[1], nil, look)
	t:SetTextColor(unpack(look[2]))
	t:SetJustifyH("LEFT")
	t:SetJustifyV("TOP")
	if width then
		t:SetWidth(width)
		t:SetWordWrap(true)
	end
	t:SetSpacing(2)
	if text then t:SetText(text) end
	return t
end

function K.Tint(color, text)
	return ("|cff%02x%02x%02x%s|r"):format(color[1] * 255, color[2] * 255, color[3] * 255, text)
end

----------------------------------------------------------------------------------------------------
-- Tooltip
----------------------------------------------------------------------------------------------------

local tip
function K.ShowTip(anchor, title, text)
	if not tip then
		tip = CreateFrame("Frame", nil, UIParent)
		tip:SetFrameStrata("TOOLTIP")
		tip:SetClampedToScreen(true)
		K.Surface(tip, "tip")
		tip.title = K.Text(tip, "body", nil, 260)
		tip.title:SetPoint("TOPLEFT", 14, -12)
		tip.text = K.Text(tip, "soft", nil, 260)
		tip.text:SetPoint("TOPLEFT", tip.title, "BOTTOMLEFT", 0, -5)
	end
	tip.title:SetText(title)
	tip.text:SetText(text or "")
	local width = math.max(tip.title:GetStringWidth(), text and tip.text:GetStringWidth() or 0)
	tip:SetSize(math.min(width, 260) + 30, tip.title:GetStringHeight() + (text and tip.text:GetStringHeight() + 5 or 0) + 25)
	tip:ClearAllPoints()
	tip:SetPoint("BOTTOM", anchor, "TOP", 0, 8)
	tip.anchor = anchor
	K.FadeIn(tip, 0.12, 0.25)
end

function K.HideTip(anchor)
	if tip and (not anchor or tip.anchor == anchor) then
		K.FadeOut(tip, 0.08)
		tip.anchor = nil
	end
end

local function giveTip(frame)
	if frame.tipTitle then K.ShowTip(frame, frame.tipTitle, frame.tipText) end
end

----------------------------------------------------------------------------------------------------
-- Buttons
----------------------------------------------------------------------------------------------------

local function hover(button, on)
	K.Glide(button, "hot", on and 1 or 0, on and 0.10 or 0.22, function(v) button.glowing:SetAlpha(v * button.glowPower) end)
end

local function clickSound()
	PlaySound(SOUNDKIT and SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON or 856)
end
K.ClickSound = clickSound

-- main: red primary button, one per view.
function K.Button(parent, text, onClick, main)
	local b = CreateFrame("Button", nil, parent)
	b:SetHeight(30)
	K.Surface(b, main and "button_red" or "button")
	b.glowing = K.Surface(b, "row", "BORDER", 0, 3)
	b.glowing:SetVertexColor(1, 0.90, 0.62)
	b.glowing:SetBlendMode("ADD")
	b.glowing:SetAlpha(0)
	b.at_hot = 0
	b.glowPower = main and 0.16 or 0.10
	b.text = K.Text(b, "plain")
	b.text:SetPoint("CENTER", 0, 0)
	b.text:SetTextColor(unpack(main and K.GOLD or K.WHITE))
	function b:SetLabel(label)
		self.text:SetText(label)
		self:SetWidth(math.max(self.minWidth or 84, math.ceil(self.text:GetStringWidth()) + 30))
	end
	function b:SetUsable(usable)
		self:SetEnabled(usable)
		self:SetAlpha(usable and 1 or 0.45)
	end
	b:SetLabel(text)
	b:SetScript("OnEnter", function(self)
		if self:IsEnabled() then hover(self, true) end
		giveTip(self)
	end)
	b:SetScript("OnLeave", function(self)
		hover(self, false)
		K.HideTip(self)
	end)
	b:SetScript("OnMouseDown", function(self)
		if self:IsEnabled() then K.Glide(self, "press", 1, 0.05, function(v) self.text:SetPoint("CENTER", 0, -1.5 * v) end) end
	end)
	b:SetScript("OnMouseUp", function(self)
		K.Glide(self, "press", 0, 0.18, function(v) self.text:SetPoint("CENTER", 0, -1.5 * v) end, { ease = easeBack })
	end)
	b.at_press = 0
	b:SetScript("OnClick", function(self)
		clickSound()
		K.HideTip(self)
		onClick(self)
	end)
	return b
end

-- Icon button without a background; title is its tooltip.
function K.SignButton(parent, sign, title, onClick, size)
	local b = CreateFrame("Button", nil, parent)
	size = size or 16
	b:SetSize(size + 12, size + 12)
	b.glowing = K.Surface(b, "row", "BORDER", 0, 3)
	b.glowing:SetVertexColor(1, 0.85, 0.5)
	b.glowing:SetAlpha(0)
	b.at_hot, b.glowPower = 0, 0.16
	b.sign = K.Sign(b, sign, size)
	b.sign:SetPoint("CENTER")
	b.color = K.SOFT
	b.tipTitle = title
	b:SetScript("OnEnter", function(self)
		hover(self, true)
		self.sign:SetVertexColor(unpack(K.WHITE))
		giveTip(self)
	end)
	b:SetScript("OnLeave", function(self)
		hover(self, false)
		self.sign:SetVertexColor(unpack(self.color))
		K.HideTip(self)
	end)
	b:SetScript("OnClick", function(self)
		clickSound()
		K.HideTip(self)
		onClick(self)
	end)
	return b
end

function K.CloseButton(parent, onClick, title)
	local b = K.SignButton(parent, "close", title, onClick, 14)
	b:SetSize(26, 26)
	K.Surface(b, "button_red")
	b.color = K.GOLD
	b.sign:SetVertexColor(unpack(K.GOLD))
	return b
end

-- Checkbox. Call Refresh after the value changes elsewhere.
function K.Switch(parent, get, set)
	local b = CreateFrame("Button", nil, parent)
	b:SetSize(24, 24)
	K.Surface(b, "box")
	b.glowing = K.Surface(b, "row", "BORDER", 0, 3)
	b.glowing:SetVertexColor(1, 0.85, 0.5)
	b.glowing:SetAlpha(0)
	b.at_hot, b.glowPower = 0, 0.16
	b.mark = b:CreateTexture(nil, "ARTWORK")
	K.Art(b.mark, "mark")
	b.mark:SetPoint("CENTER", 1, 1)
	local function draw(v)
		b.mark:SetAlpha(math.min(math.max(v, 0), 1))
		b.mark:SetSize(12 + 10 * v, 12 + 10 * v)
	end
	function b:Refresh(quick)
		local want = get() and 1 or 0
		if quick or self.at_pos == nil then
			stop(self, "pos")
			self.at_pos = want
			draw(want)
		else
			K.Glide(self, "pos", want, 0.18, draw, { ease = want == 1 and easeBack or nil })
		end
	end
	function b:SetUsable(usable)
		self:SetEnabled(usable)
		self:SetAlpha(usable and 1 or 0.4)
	end
	b:SetScript("OnClick", function(self)
		clickSound()
		set(not get())
		self:Refresh()
	end)
	b:SetScript("OnEnter", function(self)
		hover(self, true)
		giveTip(self)
	end)
	b:SetScript("OnLeave", function(self)
		hover(self, false)
		K.HideTip(self)
	end)
	b:Refresh(true)
	return b
end

-- Checkbox with a clickable label.
function K.SwitchLine(parent, label, get, set, width)
	local line = CreateFrame("Button", nil, parent)
	line.switch = K.Switch(line, get, set)
	line.switch:SetPoint("LEFT", 0, 0)
	line.text = K.Text(line, "plain", label, width - 36)
	line.text:SetPoint("LEFT", 34, 0)
	line:SetSize(width, math.max(28, line.text:GetStringHeight() + 8))
	line:SetScript("OnClick", function() line.switch:Click() end)
	line:SetScript("OnEnter", function(self)
		hover(self.switch, true)
		giveTip(self)
	end)
	line:SetScript("OnLeave", function(self)
		hover(self.switch, false)
		K.HideTip(self)
	end)
	return line
end

function K.Card(parent, clickable)
	local card = CreateFrame(clickable and "Button" or "Frame", nil, parent)
	K.Surface(card, "card")
	if clickable then
		card.glowing = K.Surface(card, "card_hot", "BORDER")
		card.glowing:SetAlpha(0)
		card.at_hot, card.glowPower = 0, 1
		card:SetScript("OnEnter", function(self)
			hover(self, true)
			giveTip(self)
		end)
		card:SetScript("OnLeave", function(self)
			hover(self, false)
			K.HideTip(self)
		end)
	end
	return card
end

-- Horizontal bar, animated.
function K.Bar(parent, width, height)
	local bar = CreateFrame("Frame", nil, parent)
	bar:SetSize(width, height)
	local rim = K.Surface(bar, "row", "BACKGROUND", 0, -1)
	rim:SetVertexColor(0.42, 0.31, 0.17)
	K.Surface(bar, "row", "BACKGROUND", 1):SetVertexColor(0.06, 0.04, 0.03)
	bar.fill = CreateFrame("Frame", nil, bar)
	bar.fill:SetPoint("LEFT")
	bar.fill:SetHeight(height)
	bar.color = K.Surface(bar.fill, "bar", "ARTWORK")
	bar.at_share = 0
	-- quick: skip the animation when the bar is reused for another item.
	function bar:SetShare(share, color, quick)
		share = math.min(math.max(share, 0), 1)
		if quick then self.at_share = nil end
		self.color:SetVertexColor(unpack(color or K.GOLD))
		K.Glide(self, "share", share, 0.35, function(v)
			local w = width * v
			self.fill:SetShown(w > 1)
			self.fill:SetWidth(math.max(w, height))
		end)
	end
	return bar
end

----------------------------------------------------------------------------------------------------
-- Menus
----------------------------------------------------------------------------------------------------

local menu
local MENU_ROW = 28

local function closeMenu()
	if menu and menu:IsShown() then
		menu.catcher:Hide()
		K.FadeOut(menu, 0.10)
	end
end
K.CloseMenu = closeMenu

local function menuRow(i)
	local row = menu.rows[i]
	if row then return row end
	row = CreateFrame("Button", nil, menu)
	row.back = K.Surface(row, "row")
	row.back:SetVertexColor(1, 0.80, 0.40, 0.16)
	row.back:Hide()
	row.check = K.Sign(row, "check", 14, K.GOLD)
	row.check:SetPoint("TOPLEFT", 9, -7)
	row.text = K.Text(row, "plain")
	row.text:SetPoint("TOPLEFT", 30, -8)
	row.note = K.Text(row, "soft")
	row.note:SetPoint("TOPLEFT", row.text, "BOTTOMLEFT", 0, -3)
	row:SetScript("OnEnter", function(self) self.back:SetShown(self:IsEnabled()) end)
	row:SetScript("OnLeave", function(self) self.back:Hide() end)
	row:SetScript("OnClick", function(self)
		clickSound()
		closeMenu()
		self.item.func()
	end)
	menu.rows[i] = row
	return row
end

-- items: { text, func, checked, note, disabled, title, danger, font }. Opens upwards near the bottom of the
-- screen.
function K.Menu(anchor, items, width)
	if menu and menu:IsShown() and menu.anchor == anchor then
		closeMenu()
		return
	end
	if not menu then
		menu = CreateFrame("Frame", "OverseerMenu", UIParent)
		menu:SetFrameStrata("FULLSCREEN_DIALOG")
		K.CloseOnEscape("OverseerMenu", menu)
		menu:SetScript("OnHide", function() menu.catcher:Hide() end)
		menu:SetClampedToScreen(true)
		menu:EnableMouse(true)
		menu.rows = {}
		K.Surface(menu, "tip")
		menu.catcher = CreateFrame("Button", nil, UIParent)
		menu.catcher:SetFrameStrata("FULLSCREEN")
		menu.catcher:SetAllPoints(UIParent)
		menu.catcher:RegisterForClicks("AnyDown")
		menu.catcher:SetScript("OnClick", closeMenu)
	end
	menu.anchor = anchor
	width = math.max(width or 0, 150)
	for i, item in ipairs(items) do
		local row = menuRow(i)
		row.text:SetWidth(0)
		useFont(row.text, "GameFontHighlight", item.font)
		row.text:SetText(item.text)
		width = math.max(width, math.min(row.text:GetStringWidth() + 60, 340))
	end
	local y = -8
	for i, item in ipairs(items) do
		local row = menuRow(i)
		row.item = item
		row.text:SetWidth(width - 60)
		row.note:SetWidth(width - 60)
		row.note:SetText(item.note or "")
		row.check:SetShown(item.checked == true)
		row:SetEnabled(not item.title and not item.disabled)
		row.text:SetTextColor(unpack(item.title and K.GOLD or item.disabled and K.FAINT or item.danger and K.BAD or K.WHITE))
		local height = math.max(MENU_ROW, row.text:GetStringHeight() + (item.note and row.note:GetStringHeight() + 3 or 0) + 15)
		row:SetSize(width - 16, height)
		row:SetPoint("TOPLEFT", 8, y)
		row.back:Hide()
		row:Show()
		y = y - height
	end
	for i = #items + 1, #menu.rows do menu.rows[i]:Hide() end
	menu:SetSize(width, -y + 8)
	menu:ClearAllPoints()
	local bottom = (anchor:GetBottom() or 400) * anchor:GetEffectiveScale() / UIParent:GetEffectiveScale()
	local up = bottom < -y + 20
	menu.catcher:Show()
	menu:Show()
	K.Animate(menu, "fade", 0.16, function(t)
		menu:SetAlpha(t)
		if up then menu:SetPoint("BOTTOMLEFT", anchor, "TOPLEFT", 0, 4 - 8 * (1 - t))
		else menu:SetPoint("TOPLEFT", anchor, "BOTTOMLEFT", 0, -4 + 8 * (1 - t)) end
	end)
end

function K.MenuOpen()
	return menu ~= nil and menu:IsShown()
end

-- Dropdown. choices() returns menu items; the checked one is the label.
function K.Choice(parent, width, choices)
	local b = CreateFrame("Button", nil, parent)
	b:SetSize(width, 30)
	K.Surface(b, "button")
	b.glowing = K.Surface(b, "row", "BORDER", 0, 3)
	b.glowing:SetVertexColor(1, 0.90, 0.62)
	b.glowing:SetBlendMode("ADD")
	b.glowing:SetAlpha(0)
	b.at_hot, b.glowPower = 0, 0.12
	b.text = K.Text(b, "plain", nil, width - 40)
	b.text:SetPoint("LEFT", 13, 0)
	b.arrow = K.Sign(b, "down", 13)
	b.arrow:SetPoint("RIGHT", -10, -1)
	function b:Refresh()
		local label = ""
		for _, item in ipairs(choices()) do
			if item.checked then label = item.text end
		end
		self.text:SetText(label)
	end
	function b:SetUsable(usable)
		self:SetEnabled(usable)
		self:SetAlpha(usable and 1 or 0.45)
	end
	b:SetScript("OnEnter", function(self)
		hover(self, true)
		giveTip(self)
	end)
	b:SetScript("OnLeave", function(self)
		hover(self, false)
		K.HideTip(self)
	end)
	b:SetScript("OnClick", function(self)
		clickSound()
		K.HideTip(self)
		K.Menu(self, choices(), width)
	end)
	return b
end

----------------------------------------------------------------------------------------------------
-- Virtual scroll list
----------------------------------------------------------------------------------------------------

function K.List(parent, rowHeight, build, bind)
	local list = CreateFrame("Frame", nil, parent)
	list:SetClipsChildren(true)
	list:EnableMouseWheel(true)
	list.rows, list.items, list.at_scroll = {}, {}, 0

	local thumb = CreateFrame("Frame", nil, list)
	thumb:SetFrameLevel(list:GetFrameLevel() + 20)
	thumb:SetWidth(9)
	thumb:EnableMouse(true)
	K.Surface(thumb, "thumb")

	local function range()
		return math.max(#list.items * rowHeight - list:GetHeight(), 0)
	end

	local function draw(offset)
		local height = list:GetHeight()
		local first = math.floor(offset / rowHeight)
		local count = math.ceil(height / rowHeight) + 1
		local most = range()
		while #list.rows < count do
			local row = CreateFrame("Button", nil, list)
			row:SetHeight(rowHeight)
			build(row)
			list.rows[#list.rows + 1] = row
		end
		-- Rows are assigned by index modulo, so a visible row keeps its item while scrolling.
		count = #list.rows
		for index = first + 1, first + count do
			local row = list.rows[(index - 1) % count + 1]
			local item = list.items[index]
			if item then
				if row.item ~= item or list.stale then
					row.item = item
					bind(row, item)
				end
				row:SetPoint("TOPLEFT", 0, offset - (index - 1) * rowHeight)
				row:SetPoint("TOPRIGHT", most > 0 and -14 or 0, offset - (index - 1) * rowHeight)
				row:Show()
			else
				row.item = nil
				row:Hide()
			end
		end
		list.stale = false
		thumb:SetShown(most > 0)
		if most > 0 then
			local size = math.max(height * height / (#list.items * rowHeight), 28)
			thumb:SetHeight(size)
			thumb:SetPoint("TOPRIGHT", 0, -(height - size) * offset / most)
		end
	end

	function list:ScrollTo(offset, quick)
		offset = math.min(math.max(offset, 0), range())
		self.goal = offset
		if quick then
			stop(self, "scroll")
			self.at_scroll = offset
			draw(offset)
		else
			K.Glide(self, "scroll", offset, 0.28, draw)
		end
	end

	function list:SetItems(items)
		self.items = items
		self.stale = true
		self:ScrollTo(self.goal or 0, true)
	end

	-- Rebinds visible rows without scrolling.
	function list:Refresh()
		self.stale = true
		draw(self.at_scroll)
	end

	list:SetScript("OnMouseWheel", function(self, delta)
		self:ScrollTo((self.goal or 0) - delta * rowHeight * 2.2)
	end)
	list:SetScript("OnSizeChanged", function(self) self:ScrollTo(self.goal or 0, true) end)

	thumb:SetScript("OnMouseDown", function(self)
		local _, y = GetCursorPosition()
		local start = list.goal or 0
		local scale = list:GetEffectiveScale()
		self:SetScript("OnUpdate", function()
			local _, now = GetCursorPosition()
			local room = list:GetHeight() - self:GetHeight()
			if room > 0 then list:ScrollTo(start + (y - now) / scale * range() / room, true) end
		end)
	end)
	local function release(self) self:SetScript("OnUpdate", nil) end
	thumb:SetScript("OnMouseUp", release)
	thumb:SetScript("OnHide", release)
	return list
end

----------------------------------------------------------------------------------------------------
-- Edit boxes and dialogs
----------------------------------------------------------------------------------------------------

function K.Search(parent, width, hint, onChange)
	local box = CreateFrame("EditBox", nil, parent)
	box:SetSize(width, 28)
	K.Surface(box, "field")
	useFont(box, "GameFontHighlight")
	box:SetTextInsets(32, 28, 0, 0)
	box:SetAutoFocus(false)
	box:SetMaxLetters(60)
	K.Sign(box, "search", 14, K.FAINT):SetPoint("LEFT", 11, 0)
	box.hint = K.Text(box, "soft", hint)
	box.hint:SetTextColor(unpack(K.FAINT))
	box.hint:SetPoint("LEFT", 32, 0)
	box.clear = K.SignButton(box, "close", ns.L.CLEAR, function() box:SetText("") end, 11)
	box.clear:SetPoint("RIGHT", -3, 0)
	box.clear:Hide()
	box:SetScript("OnTextChanged", function(self)
		local text = self:GetText()
		self.hint:SetShown(text == "")
		self.clear:SetShown(text ~= "")
		onChange(text)
	end)
	box:SetScript("OnEscapePressed", box.ClearFocus)
	box:SetScript("OnEnterPressed", box.ClearFocus)
	return box
end

local dialog
local function openDialog(title, text, height)
	if not dialog then
		dialog = CreateFrame("Frame", "OverseerDialog", UIParent)
		dialog:SetFrameStrata("DIALOG")
		dialog:SetToplevel(true)
		dialog:EnableMouse(true)
		dialog:SetPoint("CENTER", 0, 60)
		K.Surface(dialog, "tip")
		dialog.title = K.Text(dialog, "head", nil, 420)
		dialog.title:SetPoint("TOPLEFT", 24, -22)
		dialog.text = K.Text(dialog, "plain", nil, 420)
		dialog.text:SetPoint("TOPLEFT", dialog.title, "BOTTOMLEFT", 0, -10)
		dialog.yes = K.Button(dialog, "OK", function() dialog.onYes() end, true)
		dialog.yes:SetPoint("BOTTOMRIGHT", -22, 20)
		dialog.no = K.Button(dialog, "OK", function() dialog:Hide() end)
		dialog.no:SetPoint("RIGHT", dialog.yes, "LEFT", -10, 0)
		dialog.field = CreateFrame("Frame", nil, dialog)
		dialog.field:SetPoint("TOPLEFT", dialog.text, "BOTTOMLEFT", 0, -12)
		K.Surface(dialog.field, "field")
		-- A multi-line EditBox grows with its text, so it goes into a scroll frame.
		local view = CreateFrame("ScrollFrame", nil, dialog.field)
		view:SetPoint("TOPLEFT", 0, -4)
		view:SetPoint("BOTTOMRIGHT", 0, 4)
		view:EnableMouseWheel(true)
		view:SetScript("OnMouseWheel", function(self, delta)
			self:SetVerticalScroll(math.min(math.max(self:GetVerticalScroll() - delta * 40, 0), self:GetVerticalScrollRange()))
		end)
		dialog.view = view
		dialog.box = CreateFrame("EditBox", nil, view)
		useFont(dialog.box, "GameFontHighlight")
		dialog.box:SetTextInsets(12, 12, 4, 4)
		dialog.box:SetSize(420, 22)
		view:SetScrollChild(dialog.box)
		dialog.field:EnableMouse(true)
		dialog.field:SetScript("OnMouseDown", function() dialog.box:SetFocus() end)
		dialog.box:SetAutoFocus(false)
		dialog.box:SetScript("OnEscapePressed", function() dialog:Hide() end)
		K.CloseOnEscape("OverseerDialog", dialog)
	end
	dialog.title:SetText(title)
	dialog.text:SetText(text)
	dialog.field:SetShown(height ~= nil)
	dialog.field:SetSize(420, height or 1)
	dialog.view:SetVerticalScroll(0)
	dialog:SetSize(468, dialog.title:GetStringHeight() + dialog.text:GetStringHeight() + (height and height + 12 or 0) + 104)
	K.FadeIn(dialog, 0.16)
	return dialog
end

function K.Ask(title, text, yes, onYes)
	local d = openDialog(title, text)
	d.yes:SetLabel(yes)
	d.no:SetLabel(ns.L.CANCEL)
	d.no:Show()
	d.onYes = function()
		d:Hide()
		onYes()
	end
end

function K.AskName(title, text, onName)
	local d = openDialog(title, text, 30)
	d.box:SetMultiLine(false)
	d.box:SetHeight(22)
	d.box:SetMaxLetters(30)
	d.box:SetText("")
	d.yes:SetLabel(ns.L.SAVE)
	d.no:SetLabel(ns.L.CANCEL)
	d.no:Show()
	d.onYes = function()
		local name = strtrim(d.box:GetText())
		if name == "" then return end
		d:Hide()
		onName(name)
	end
	d.box:SetScript("OnEnterPressed", d.onYes)
	d.box:SetFocus()
end

-- There is no clipboard API: show the text selected for Ctrl+C.
function K.Copy(title, text)
	local d = openDialog(title, ns.L.COPY_HOW, 190)
	d.box:SetMultiLine(true)
	d.box:SetMaxLetters(0)
	d.box:SetScript("OnEnterPressed", nil)
	d.box:SetText(text)
	d.box:HighlightText()
	d.box:SetFocus()
	d.yes:SetLabel(ns.L.CLOSE)
	d.no:Hide()
	d.onYes = function() d:Hide() end
end

----------------------------------------------------------------------------------------------------
-- Toast
----------------------------------------------------------------------------------------------------

local toast
-- Returns the toast. If combat hides it and toast.again is set, that function is called afterwards.
function K.Toast(icon, title, text, action, onAction, seconds, onClose)
	if ns.InCombat() then return end
	-- A toast with onClose is a question; do not replace it with a plain one.
	if toast and toast:IsShown() and toast.onClose and not onClose then return end
	if not toast then
		toast = CreateFrame("Frame", nil, UIParent)
		toast:SetFrameStrata("DIALOG")
		toast:EnableMouse(true)
		K.Surface(toast, "tip")
		toast.icon = K.Icon(toast, nil, 48)
		toast.icon:SetPoint("LEFT", 16, 0)
		toast.title = K.Text(toast, "body", nil, 300)
		toast.title:SetPoint("TOPLEFT", 82, -16)
		toast.title:SetTextColor(unpack(K.GOLD))
		toast.text = K.Text(toast, "plain", nil, 300)
		toast.text:SetPoint("TOPLEFT", toast.title, "BOTTOMLEFT", 0, -5)
		toast.close = K.CloseButton(toast, function()
			local close = toast.onClose
			toast.onClose = nil
			K.HideToast()
			if close then close() end
		end, ns.L.CLOSE)
		toast.close:SetPoint("TOPRIGHT", -8, -8)
		toast.button = K.Button(toast, "OK", function()
			toast.onClose = nil
			K.HideToast()
			toast.onAction()
		end, true)
		toast.button:SetPoint("TOPLEFT", toast.text, "BOTTOMLEFT", 0, -11)
	end
	K.SetIcon(toast.icon, icon)
	toast.title:SetText(title)
	toast.text:SetText(text)
	toast.button:SetShown(action ~= nil)
	if action then toast.button:SetLabel(action) end
	toast.onAction, toast.onClose, toast.again = onAction, onClose, nil
	toast:SetSize(420, math.max(toast.title:GetStringHeight() + toast.text:GetStringHeight() + (action and 41 or 0) + 38, 84))
	toast:Show()
	K.Animate(toast, "fade", 0.32, function(t)
		toast:SetAlpha(math.min(t * 1.4, 1))
		toast:SetPoint("TOP", UIParent, "TOP", 0, -90 - 46 * t)
	end, { ease = easeBack })
	if toast.timer then toast.timer:Cancel() end
	toast.timer = seconds and C_Timer.NewTimer(seconds, K.HideToast) or nil
	return toast
end

function K.ResetDialogs()
	for _, frame in ipairs({ toast or false, dialog or false, tip or false, menu or false }) do
		if frame then frame:Hide() end
	end
	toast, dialog, tip, menu = nil, nil, nil, nil
end

function K.HideToast()
	if not toast then return end
	toast.again = nil
	K.FadeOut(toast, 0.2)
end

ns.On("PLAYER_REGEN_DISABLED", function()
	if toast and toast:IsShown() then
		toast:Hide()
		if toast.again then ns.AfterCombat("toast", toast.again) end
	end
	if dialog and dialog:IsShown() then dialog:Hide() end
end)

----------------------------------------------------------------------------------------------------
-- Segmented control. items: { id, text, tip }, tip() returns the tooltip text.
----------------------------------------------------------------------------------------------------

function K.Segments(parent, width, items, onPick)
	local bar = CreateFrame("Frame", nil, parent)
	bar:SetSize(width, 32)
	K.Surface(bar, "field")
	local each = (width - 6) / #items
	local pill = CreateFrame("Frame", nil, bar)
	pill:SetSize(each, 26)
	K.Surface(pill, "pill")
	bar.buttons = {}
	local function color(button)
		button.text:SetTextColor(unpack(button.id == bar.value and K.WHITE or K.SOFT))
	end
	for i, item in ipairs(items) do
		local b = CreateFrame("Button", nil, bar)
		b:SetSize(each, 26)
		b:SetPoint("LEFT", 3 + (i - 1) * each, 0)
		b:SetFrameLevel(pill:GetFrameLevel() + 2)
		b.id = item.id
		b.text = K.Text(b, "plain", item.text)
		b.text:SetPoint("CENTER")
		b:SetScript("OnEnter", function(self)
			self.text:SetTextColor(unpack(K.WHITE))
			if item.tip then K.ShowTip(self, item.text, item.tip()) end
		end)
		b:SetScript("OnLeave", function(self)
			color(self)
			K.HideTip(self)
		end)
		b:SetScript("OnClick", function(self)
			clickSound()
			K.HideTip(self)
			bar:Pick(self.id)
			onPick(self.id)
		end)
		bar.buttons[i] = b
	end
	function bar:Pick(id)
		self.value = id
		pill:SetShown(id ~= nil)
		for i, b in ipairs(self.buttons) do
			color(b)
			if b.id == id then
				K.Glide(self, "pill", 3 + (i - 1) * each, 0.24, function(x) pill:SetPoint("LEFT", x, 0) end, { ease = easeBack })
			end
		end
	end
	function bar:SetText(id, text)
		for _, b in ipairs(self.buttons) do
			if b.id == id then b.text:SetText(text) end
		end
	end
	return bar
end
