local _, ns = ...
local K, L = ns.Kit, ns.L

-- FPS meter with an 84 second graph. Bar: slowest frame of the second. Tip: average. White line: graphics changed.
local M = {}
ns.Meter = M

local BARS, STEP, HEIGHT = 84, 2, 40
local WIDTH = BARS * STEP
local frame

local frames, seconds, worst = 0, 0, 0
local history, lows, marks = {}, {}, {}
local head = 0

-- Histogram of frame times in 1 ms buckets. Two alternating 10 s windows, so the 1% low covers 20 s at most.
local counts, older, total, olderTotal, age = {}, {}, 0, 0, 0

local function slowest()
	local all = total + olderTotal
	if all < 50 then return nil end
	local rest = all / 100
	for ms = 250, 1, -1 do
		rest = rest - (counts[ms] or 0) - (older[ms] or 0)
		if rest <= 0 then return 1000 / ms end
	end
end

local function color(fps)
	local goal = ns.db.goal
	if fps >= goal * 0.95 then return K.GOOD end
	if fps >= goal * 0.6 then return K.WARN end
	return K.BAD
end

local function draw()
	local top = ns.db.goal * 1.15
	for i = 1, BARS do top = math.max(top, history[i] or 0) end
	for i = 1, BARS do
		local slot = (head + i - 1) % BARS + 1
		local fps, low = history[slot], lows[slot]
		local bar, dip, mark = frame.bars[i], frame.dips[i], frame.marks[i]
		if fps then
			local lowHeight = math.max(HEIGHT * low / top, 1)
			local c = color(fps)
			bar:SetHeight(lowHeight)
			bar:SetColorTexture(c[1], c[2], c[3], 0.95)
			dip:SetHeight(math.max(HEIGHT * fps / top - lowHeight, 0.1))
			dip:SetColorTexture(c[1] * 0.6, c[2] * 0.6, c[3] * 0.6, 0.55)
		end
		bar:SetShown(fps ~= nil)
		dip:SetShown(fps ~= nil)
		mark:SetShown(marks[slot] ~= nil)
	end
	frame.goal:SetPoint("BOTTOMLEFT", frame.graph, "BOTTOMLEFT", 0, HEIGHT * ns.db.goal / top)
end

local function everySecond()
	local fps = frames / seconds
	head = head % BARS + 1
	history[head] = fps
	lows[head] = 1 / math.max(worst, 0.001)
	marks[head] = M.pending
	M.pending = nil
	frames, seconds, worst = 0, 0, 0
	age = age + 1
	if age >= 10 then
		counts, older = older, counts
		olderTotal, total, age = total, 0, 0
		wipe(counts)
	end
	frame.number:SetText(math.floor(fps + 0.5))
	frame.number:SetTextColor(unpack(color(fps)))
	local low = slowest()
	frame.low:SetText(low and L.METER_LOW:format(math.floor(low + 0.5)) or "")
	local addons = ns.Addons.TotalCost(true)
	frame.addons:SetText(addons > 0 and L.METER_ADDONS:format(ns.Number(addons, 1)) or "")
	if ns.db.meter.graph then draw() end
end

local function onUpdate(_, elapsed)
	-- Over a second is a loading screen, not a frame.
	if elapsed > 1 then return end
	frames = frames + 1
	seconds = seconds + elapsed
	if elapsed > worst then worst = elapsed end
	local ms = math.min(math.floor(elapsed * 1000 + 0.5), 250)
	counts[ms] = (counts[ms] or 0) + 1
	total = total + 1
	if seconds >= 1 then everySecond() end
end

local function layout()
	local db = ns.db.meter
	frame:SetScale(db.scale)
	frame.graph:SetShown(db.graph)
	frame:SetSize(WIDTH + 24, db.graph and 100 or 48)
	frame:EnableMouse(not db.locked)
	frame:ClearAllPoints()
	if db.x then
		frame:SetPoint("CENTER", UIParent, "BOTTOMLEFT", db.x / db.scale, db.y / db.scale)
	else
		frame:SetPoint("LEFT", UIParent, "LEFT", 12, 20)
	end
end

local function save()
	local db = ns.db.meter
	local x, y = frame:GetCenter()
	db.x, db.y = x * db.scale, y * db.scale
end

function M.Set(key, value)
	ns.db.meter[key] = value
	M.Layout()
	ns.Say("METER")
end
M.SIZES = { 0.8, 1, 1.25, 1.5 }

local function menuItems()
	local db = ns.db.meter
	local function toggle(key)
		return function() M.Set(key, not db[key]) end
	end
	local items = {
		{ text = L.METER, title = true },
		{ text = L.METER_GRAPH, checked = db.graph, func = toggle("graph") },
		{ text = L.METER_LOCK, note = L.METER_LOCK_NOTE, checked = db.locked, func = toggle("locked") },
	}
	for _, size in ipairs(M.SIZES) do
		items[#items + 1] = { text = L.SIZE:format(size * 100), checked = db.scale == size, func = function() M.Set("scale", size) end }
	end
	items[#items + 1] = { text = L.METER_HIDE, func = function() M.Show(false) end }
	return items
end

local function build()
	frame = CreateFrame("Frame", nil, UIParent)
	frame:SetFrameStrata("LOW")
	frame:SetClampedToScreen(true)
	frame:SetMovable(true)
	frame:RegisterForDrag("LeftButton")
	K.Surface(frame, "tip")
	frame.number = K.Text(frame, "huge")
	frame.number:SetPoint("TOPLEFT", 14, -11)
	local unit = K.Text(frame, "soft", L.FPS)
	unit:SetPoint("BOTTOMLEFT", frame.number, "BOTTOMRIGHT", 5, 2)
	frame.low = K.Text(frame, "soft")
	frame.low:SetPoint("TOPRIGHT", -13, -9)
	frame.addons = K.Text(frame, "soft")
	frame.addons:SetPoint("TOPRIGHT", -13, -25)
	frame.graph = CreateFrame("Frame", nil, frame)
	frame.graph:SetSize(WIDTH, HEIGHT)
	frame.graph:SetPoint("BOTTOMLEFT", 12, 11)
	frame.bars, frame.dips, frame.marks = {}, {}, {}
	for i = 1, BARS do
		local bar = frame.graph:CreateTexture(nil, "ARTWORK")
		bar:SetWidth(STEP)
		bar:SetPoint("BOTTOMLEFT", (i - 1) * STEP, 0)
		bar:Hide()
		local dip = frame.graph:CreateTexture(nil, "ARTWORK")
		dip:SetWidth(STEP)
		dip:SetPoint("BOTTOM", bar, "TOP")
		dip:Hide()
		local mark = frame.graph:CreateTexture(nil, "OVERLAY")
		mark:SetSize(2, HEIGHT)
		mark:SetPoint("BOTTOMLEFT", (i - 1) * STEP, 0)
		mark:SetColorTexture(1, 1, 1, 0.9)
		mark:Hide()
		frame.bars[i], frame.dips[i], frame.marks[i] = bar, dip, mark
	end
	frame.goal = frame.graph:CreateTexture(nil, "OVERLAY")
	frame.goal:SetSize(WIDTH, 1)
	frame.goal:SetColorTexture(1, 0.9, 0.7, 0.35)
	frame.goal:SetPoint("BOTTOMLEFT")
	frame:SetScript("OnUpdate", onUpdate)
	frame:SetScript("OnDragStart", frame.StartMoving)
	frame:SetScript("OnDragStop", function(self)
		self:StopMovingOrSizing()
		save()
		layout()
	end)
	frame:SetScript("OnMouseUp", function(self, button)
		if button == "RightButton" then K.Menu(self, menuItems()) end
	end)
	frame:SetScript("OnEnter", function(self)
		local lines = {}
		for i = #M.log, math.max(#M.log - 3, 1), -1 do lines[#lines + 1] = M.log[i] end
		K.ShowTip(self, L.METER, L.METER_HELP .. (#lines > 0 and "\n\n" .. table.concat(lines, "\n") or ""))
	end)
	frame:SetScript("OnLeave", K.HideTip)
end

M.log = {}
ns.Listen("MARK", function(level)
	M.pending = level
	M.log[#M.log + 1] = date("%H:%M:%S") .. "  " .. L.MARK:format(L["LEVEL_" .. level])
	if #M.log > 20 then table.remove(M.log, 1) end
end)

function M.Show(on)
	ns.db.meter.on = on
	if on then
		if not frame then build() end
		layout()
		frames, seconds, worst = 0, 0, 0
		K.FadeIn(frame, 0.2)
	elseif frame then
		K.FadeOut(frame, 0.15)
	end
	ns.Say("METER")
end

function M.Reset()
	if frame then
		frame:Hide()
		frame = nil
	end
	if ns.db.meter.on then M.Show(true) end
end

function M.Layout()
	if frame then layout() end
end

function Overseer_ToggleMeter()
	M.Show(not ns.db.meter.on)
end
