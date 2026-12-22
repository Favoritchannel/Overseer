-- Writes what is on the screen as JSON for tools/paint.py.
return function(client, path)
	local STRATA = { WORLD = 0, BACKGROUND = 1, LOW = 2, MEDIUM = 3, HIGH = 4, DIALOG = 5, FULLSCREEN = 6, FULLSCREEN_DIALOG = 7, TOOLTIP = 8 }
	local LAYER = { BACKGROUND = 0, BORDER = 1, ARTWORK = 2, OVERLAY = 3 }
	local out = {}
	local function q(v)
		if type(v) == "string" then return '"' .. v:gsub('[\\"]', "\\%0"):gsub("\n", "\\n") .. '"' end
		if type(v) == "table" then local p = {} for i, x in ipairs(v) do p[i] = q(x) end return "[" .. table.concat(p, ",") .. "]" end
		if v == nil then return "null" end
		return tostring(v)
	end
	local order = 0
	local function walk(f, clip)
		if not f.shown or f.alpha == 0 then return end
		if f.clips then
			local l, b, w, h = client.rect(f)
			if l then
				local c = { l, b, l + w, b + h }
				if clip then c = { math.max(c[1], clip[1]), math.max(c[2], clip[2]), math.min(c[3], clip[3]), math.min(c[4], clip[4]) } end
				clip = c
			end
		end
		local function region(r)
			if not r.shown or r.alpha == 0 then return end
			local l, b, w, h = client.rect(r)
			if not l then return end
			order = order + 1
			local e = { "strata", STRATA[f:GetFrameStrata()], "level", f.level, "layer", LAYER[r.layer or "ARTWORK"], "sub", r.sub or 0, "order", order,
				"rect", { l, b, w, h }, "alpha", r:GetEffectiveAlpha(), "scale", r:GetEffectiveScale() }
			local function put(k, v) if v ~= nil then e[#e + 1] = k e[#e + 1] = v end end
			put("clip", clip)
			if r.kind == "Texture" then
				put("file", r.file and tostring(r.file)) put("fill", r.fill) put("slice", r.slice) put("tiled", r.tiled) put("coords", r.coords) put("tint", r.tint) put("blend", r.blend)
			else
				put("lines", client.lines(r)) put("size", r.size) put("face", r.face) put("color", r.color or { 1, 1, 1, 1 }) put("justify", r.justify or "CENTER") put("spacing", r.spacing or 0) put("shadow", r.shadow)
			end
			local s = {}
			for i = 1, #e, 2 do s[#s + 1] = '"' .. e[i] .. '":' .. q(e[i + 1]) end
			out[#out + 1] = "{" .. table.concat(s, ",") .. "}"
		end
		for _, r in ipairs(f.regions) do region(r) end
		if f.kind == "EditBox" and f.text and f.text ~= "" then region(setmetatable({ kind = "FontString", parent = f, points = { { "LEFT", f, "LEFT", 30, 0 } }, shown = true, alpha = 1, scale = 1, text = f.text, size = 12, layer = "ARTWORK" }, getmetatable(f))) end
		for _, c in ipairs(f.children) do walk(c, clip) end
	end
	walk(UIParent)
	local file = assert(io.open(path, "w"))
	file:write('{"width":' .. client.width .. ',"height":' .. client.height .. ',"items":[' .. table.concat(out, ",\n") .. "]}")
	file:close()
end
