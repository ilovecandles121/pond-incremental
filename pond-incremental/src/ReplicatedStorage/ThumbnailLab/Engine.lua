--!nocheck
-- ThumbnailLab / Engine. A tiny pixel-art painter + stage for building store thumbnails and the icon in the game's own art style.
-- Inert: nothing in the game requires this. Only run it from a playtest client (it needs a PlayerGui). Safe to delete the whole ThumbnailLab folder.
local RS = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")
local AssetService = game:GetService("AssetService")
local Art = require(RS.Client.Art)
require(RS.Client.Scenery)
local pg = Players.LocalPlayer:WaitForChild("PlayerGui")

local TL = { P = Art.P }
local function rgba(r, g, b, a) return (a or 255) * 16777216 + math.floor(b + 0.5) * 65536 + math.floor(g + 0.5) * 256 + math.floor(r + 0.5) end
TL.rgba = rgba

function TL.canvas(w, h) return { w = w, h = h, buf = buffer.create(w * h * 4) } end

local function put(c, x, y, col)
	if x < 0 or y < 0 or x >= c.w or y >= c.h then return end
	local a = col // 16777216
	if a == 0 then return end
	local o = (y * c.w + x) * 4
	if a >= 255 then buffer.writeu32(c.buf, o, col); return end
	local d = buffer.readu32(c.buf, o)
	local da = d // 16777216
	if da == 0 then buffer.writeu32(c.buf, o, col); return end
	local t = a / 255
	local r = (col % 256) * t + (d % 256) * (1 - t)
	local g = ((col // 256) % 256) * t + ((d // 256) % 256) * (1 - t)
	local b = ((col // 65536) % 256) * t + ((d // 65536) % 256) * (1 - t)
	buffer.writeu32(c.buf, o, math.max(da, a) * 16777216 + math.floor(b + 0.5) * 65536 + math.floor(g + 0.5) * 256 + math.floor(r + 0.5))
end
TL.put = put

function TL.fill(c, col) for y = 0, c.h - 1 do for x = 0, c.w - 1 do buffer.writeu32(c.buf, (y * c.w + x) * 4, col) end end end
function TL.rect(c, x, y, w, h, col) for yy = y, y + h - 1 do for xx = x, x + w - 1 do put(c, xx, yy, col) end end end
function TL.ellipse(c, cx, cy, rx, ry, col)
	for y = math.floor(cy - ry), math.ceil(cy + ry) do
		local t = (y - cy) / ry
		if math.abs(t) <= 1 then
			local dx = rx * math.sqrt(1 - t * t)
			for x = math.floor(cx - dx + 0.5), math.floor(cx + dx + 0.5) do put(c, x, y, col) end
		end
	end
end
function TL.ring(c, cx, cy, rx, ry, col, dash)
	local n = math.floor(math.max(rx, ry) * 6)
	for i = 0, n - 1 do
		if not dash or (i // dash) % 2 == 0 then
			local t = i / n * math.pi * 2
			put(c, math.floor(cx + rx * math.cos(t) + 0.5), math.floor(cy + ry * math.sin(t) + 0.5), col)
		end
	end
end
-- soft light: additive-looking glow made of nested translucent ellipses
function TL.glow(c, cx, cy, r, col, strength)
	for i = r, 1, -1 do
		local a = math.floor((1 - i / r) ^ 2 * 255 * (strength or 0.5))
		if a > 0 then TL.ellipse(c, cx, cy, i, i, (col // 16777216 == 255 and col % 16777216 or col % 16777216) + a * 16777216) end
	end
end

local function noise(x, y, s) return math.noise(x, y, s) end
local function hash(x, y, s)
	local n = bit32.bxor(x * 73856093, y * 19349663, s * 83492791)
	n = (bit32.band(n, 0xFFFF) * 40503 + bit32.rshift(n, 16) * 9973) % 65536
	return n / 65536
end
TL.hash = hash

function TL.present(c)
	local img = AssetService:CreateEditableImage({ Size = Vector2.new(c.w, c.h) })
	img:WritePixelsBuffer(Vector2.zero, Vector2.new(c.w, c.h), c.buf)
	return img
end

-- ---------------------------------------------------------------- terrain
local P = Art.P
function TL.grass(c, seed)
	local g2, g3, g4, g5, g1 = P.g2, P.g3, P.g4, P.g5, P.g1
	for y = 0, c.h - 1 do
		for x = 0, c.w - 1 do
			local n = noise(x * 0.03, y * 0.03, seed) + 0.5 * noise(x * 0.11 + 7, y * 0.11, seed)
			local col = g3
			if n < -0.22 then col = g2 elseif n > 0.28 then col = g4 end
			if math.abs(n + 0.22) < 0.05 and (x + y) % 2 == 0 then col = g3 end
			if math.abs(n - 0.28) < 0.05 and (x + y) % 2 == 0 then col = g3 end
			local h = hash(x, y, seed)
			if h > 0.992 then col = g5 elseif h < 0.012 then col = g1 end
			put(c, x, y, col)
		end
	end
end

function TL.blob(cx, cy, rx, ry, seed, amp)
	amp = amp or 0.1
	local B = { cx = cx, cy = cy, rx = rx, ry = ry }
	function B.dist(x, y)
		local dx, dy = (x - cx) / rx, (y - cy) / ry
		local len = math.sqrt(dx * dx + dy * dy)
		local ang = math.atan2(dy, dx)
		local R = 1 + amp * noise(math.cos(ang) * 1.4 + 3, math.sin(ang) * 1.4 + 3, seed) * 2 + amp * 0.5 * noise(math.cos(ang) * 3.1, math.sin(ang) * 3.1, seed + 9)
		return (len - R) * math.min(rx, ry)
	end
	return B
end

local W = { deep = rgba(44, 112, 184), mid = rgba(56, 134, 204), light = rgba(88, 168, 224), shallow = rgba(138, 206, 238), foam = rgba(226, 244, 252),
	wet = rgba(112, 82, 52), sand = rgba(226, 192, 122), sandD = rgba(198, 160, 96) }
TL.W = W

function TL.water(c, B, seed, pal)
	local WW = pal or W
	local box = { math.floor(B.cx - B.rx * 1.3), math.ceil(B.cx + B.rx * 1.3), math.floor(B.cy - B.ry * 1.4), math.ceil(B.cy + B.ry * 1.4) }
	for y = math.max(0, box[3]), math.min(c.h - 1, box[4]) do
		for x = math.max(0, box[1]), math.min(c.w - 1, box[2]) do
			local d = B.dist(x, y)
			if d < 6 then
				local h = hash(x, y, seed)
				if d < -0.5 then
					local depth = math.clamp(-d / (math.min(B.rx, B.ry) * 0.9), 0, 1)
					local col = if depth < 0.12 then WW.shallow elseif depth < 0.3 then WW.light elseif depth < 0.62 then WW.mid else WW.deep
					local band = noise(x * 0.05, y * 0.13, seed + 4)
					if col == WW.mid and band > 0.2 then col = WW.light elseif col == WW.deep and band > 0.25 then col = WW.mid end
					if d > -3 then col = WW.shallow end
					if (x + y) % 2 == 0 and d > -5 and d < -3 then col = WW.light end
					if hash(x // 5, y, seed + 2) > 0.962 and x % 5 < 3 and d < -4 then col = WW.shallow end
					if h > 0.9975 then col = WW.foam end
					put(c, x, y, col)
				elseif d < 2 then
					put(c, x, y, WW.wet)
				elseif d < 5 then
					local col = if (x + y) % 2 == 0 and d > 3.4 then WW.sandD else WW.sand
					if d > 4 and h > 0.5 then col = nil end
					if col then put(c, x, y, col) end
				end
			end
		end
	end
end

function TL.shade(c, fn)
	for y = 0, c.h - 1 do for x = 0, c.w - 1 do local col = fn(x, y); if col then put(c, x, y, col) end end end
end

-- ---------------------------------------------------------------- chunky pixel lettering (5x7 font)
local F = {
	A = ".###./#...#/#...#/#####/#...#/#...#/#...#", B = "####./#...#/#...#/####./#...#/#...#/####.", C = ".###./#...#/#..../#..../#..../#...#/.###.",
	D = "####./#...#/#...#/#...#/#...#/#...#/####.", E = "#####/#..../#..../####./#..../#..../#####", F = "#####/#..../#..../####./#..../#..../#....",
	G = ".###./#...#/#..../#.###/#...#/#...#/.###.", H = "#...#/#...#/#...#/#####/#...#/#...#/#...#", I = ".###./..#../..#../..#../..#../..#../.###.",
	J = "..###/...#./...#./...#./...#./#..#./.##..", K = "#...#/#..#./#.#../##.../#.#../#..#./#...#", L = "#..../#..../#..../#..../#..../#..../#####",
	M = "#...#/##.##/#.#.#/#.#.#/#...#/#...#/#...#", N = "#...#/##..#/#.#.#/#..##/#...#/#...#/#...#", O = ".###./#...#/#...#/#...#/#...#/#...#/.###.",
	P = "####./#...#/#...#/####./#..../#..../#....", R = "####./#...#/#...#/####./#.#../#..#./#...#", S = ".####/#..../#..../.###./....#/....#/####.",
	T = "#####/..#../..#../..#../..#../..#../..#..", U = "#...#/#...#/#...#/#...#/#...#/#...#/.###.", V = "#...#/#...#/#...#/#...#/#...#/.#.#./..#..",
	W = "#...#/#...#/#...#/#.#.#/#.#.#/##.##/#...#", X = "#...#/#...#/.#.#./..#../.#.#./#...#/#...#", Y = "#...#/#...#/.#.#./..#../..#../..#../..#..",
	Z = "#####/....#/...#./..#../.#.../#..../#####", ["!"] = "..#../..#../..#../..#../..#../...../..#..", ["."] = "...../...../...../...../...../.##../.##..",
	["+"] = "...../..#../..#../#####/..#../..#../.....", ["-"] = "...../...../...../#####/...../...../.....", ["?"] = ".###./#...#/....#/...#./..#../...../..#..",
	["0"] = ".###./#...#/#..##/#.#.#/##..#/#...#/.###.", ["1"] = "..#../.##../..#../..#../..#../..#../.###.", ["2"] = ".###./#...#/....#/...#./..#../.#.../#####",
	["3"] = ".###./#...#/....#/..##./....#/#...#/.###.", ["4"] = "...#./..##./.#.#./#..#./#####/...#./...#.", ["5"] = "#####/#..../####./....#/....#/#...#/.###.",
	["6"] = "..##./.#.../#..../####./#...#/#...#/.###.", ["7"] = "#####/....#/...#./..#../.#.../.#.../.#...", ["8"] = ".###./#...#/#...#/.###./#...#/#...#/.###.",
	["9"] = ".###./#...#/#...#/.####/....#/...#./.##..", ["%"] = "##..#/##..#/...#./..#../.#.../#..##/#..##", ["x"] = "...../#...#/.#.#./..#../.#.#./#...#/.....",
	[" "] = ".../.../.../.../.../.../...",
}
TL.FONT = F

function TL.textMask(str, cell, gap)
	local cells, x = {}, 0
	for i = 1, #str do
		local g = F[str:sub(i, i)] or F["?"]
		local rows = string.split(g, "/")
		for ry, row in rows do
			for rx = 1, #row do
				if row:sub(rx, rx) == "#" then table.insert(cells, { x + (rx - 1) * cell, (ry - 1) * cell }) end
			end
		end
		x += #rows[1] * cell + gap
	end
	return cells, x - gap, 7 * cell
end

function TL.title(c, str, x0, y0, cell, gap, style)
	local cells, tw, th = TL.textMask(str, cell, gap)
	local bold = style.bold or 0
	local pad = style.outline + bold + 2
	local mw, mh = tw + pad * 2 + 8, th + pad * 2 + 8
	local base = table.create(mw * mh, false)
	local function idx(x, y) return y * mw + x + 1 end
	for _, cl in cells do
		for yy = 0, cell - 1 do for xx = 0, cell - 1 do base[idx(cl[1] + xx + pad, cl[2] + yy + pad)] = true end end
	end
	local m = base
	if bold > 0 then
		m = table.create(mw * mh, false)
		for y = 0, mh - 1 do for x = 0, mw - 1 do
			if base[idx(x, y)] then
				for dy = -bold, bold do for dx = -bold, bold do
					if dx * dx + dy * dy <= bold * bold + 1 then
						local nx, ny = x + dx, y + dy
						if nx >= 0 and ny >= 0 and nx < mw and ny < mh then m[idx(nx, ny)] = true end
					end
				end end
			end
		end end
	end
	local function inMask(x, y) if x < 0 or y < 0 or x >= mw or y >= mh then return false end return m[idx(x, y)] == true end
	local ol = style.outline
	local function dilated(x, y)
		for dy = -ol, ol do for dx = -ol, ol do
			if dx * dx + dy * dy <= ol * ol + 1 and inMask(x + dx, y + dy) then return true end
		end end
		return false
	end
	for y = 0, mh - 1 do
		for x = 0, mw - 1 do
			local cx, cy = x0 + x - pad, y0 + y - pad
			if inMask(x, y) then
				local t = (y - pad) / (th + bold * 2)
				local col = if t < 0.2 then style.c1 elseif t < 0.5 then style.c2 elseif t < 0.8 then style.c3 else style.c4
				if not inMask(x, y - 1) or not inMask(x, y - 2) then col = style.hi
				elseif not inMask(x - 1, y) or not inMask(x - 2, y) then col = style.c1
				elseif not inMask(x, y + 1) or not inMask(x, y + 2) then col = style.lo
				elseif not inMask(x + 1, y) then col = style.c4 end
				put(c, cx, cy, col)
			elseif dilated(x, y) then
				put(c, cx, cy, style.ink)
			end
		end
	end
	return tw + bold * 2, th + bold * 2
end

function TL.titleShadow(c, str, x0, y0, cell, gap, outline, ox, oy, col, bold)
	local cells = TL.textMask(str, cell, gap)
	local r = outline + (bold or 0)
	for _, cl in cells do
		for yy = -r, cell - 1 + r do for xx = -r, cell - 1 + r do put(c, x0 + cl[1] + xx + ox, y0 + cl[2] + yy + oy, col) end end
	end
end

function TL.textWidth(str, cell, gap) local _, w = TL.textMask(str, cell, gap); return w end

-- ---------------------------------------------------------------- gui stage + sprites
function TL.stage(w, h)
	local old = pg:FindFirstChild("ThumbLab"); if old then old:Destroy() end
	for _, g in pg:GetChildren() do if g:IsA("ScreenGui") and g.Name ~= "ThumbLab" then g.Enabled = false end end
	local sg = Instance.new("ScreenGui"); sg.Name = "ThumbLab"; sg.IgnoreGuiInset = true; sg.DisplayOrder = 100; sg.ResetOnSpawn = false; sg.Parent = pg
	local back = Instance.new("Frame"); back.Size = UDim2.fromScale(1, 1); back.BackgroundColor3 = Color3.fromRGB(18, 18, 22); back.BorderSizePixel = 0; back.Parent = sg
	local stage = Instance.new("Frame"); stage.Name = "Stage"; stage.Size = UDim2.fromOffset(w, h); stage.AnchorPoint = Vector2.new(0.5, 0.5); stage.Position = UDim2.fromScale(0.5, 0.5)
	stage.BackgroundColor3 = Color3.new(0, 0, 0); stage.BorderSizePixel = 0; stage.ClipsDescendants = true; stage.Parent = sg
	local us = Instance.new("UIScale"); us.Parent = stage
	local vp = sg.AbsoluteSize
	us.Scale = math.min(vp.X / w, vp.Y / h)
	TL.stage_, TL.sg = stage, sg
	return stage
end

function TL.restore()
	local old = pg:FindFirstChild("ThumbLab"); if old then old:Destroy() end
	for _, g in pg:GetChildren() do if g:IsA("ScreenGui") then g.Enabled = true end end
end

function TL.image(parent, img, z, w, h)
	local l = Instance.new("ImageLabel"); l.BackgroundTransparency = 1; l.ResampleMode = Enum.ResamplerMode.Pixelated
	l.ImageContent = Content.fromObject(img); l.Size = UDim2.fromOffset(w or img.Size.X, h or img.Size.Y); l.ZIndex = z or 1; l.Parent = parent
	return l
end

-- game sprite placed by its base anchor. o.fw / o.fi crop one frame of a multi-frame sheet (rabbit 14, butterfly 12, dragonfly 11, bird 16, sparkle 7)
function TL.spr(parent, name, x, y, o)
	o = o or {}
	local s = Art.get(name)
	local sc = o.scale or 1
	local fw = o.fw or s.img.Size.X
	local l = Instance.new("ImageLabel"); l.BackgroundTransparency = 1; l.ResampleMode = Enum.ResamplerMode.Pixelated
	l.ImageContent = Content.fromObject(s.img)
	if o.fw then l.ImageRectSize = Vector2.new(fw, s.img.Size.Y); l.ImageRectOffset = Vector2.new((o.fi or 0) * fw, 0) end
	l.Size = UDim2.fromOffset(fw * sc, s.img.Size.Y * sc)
	l.Position = UDim2.fromOffset(math.floor(x - s.px * sc), math.floor(y - s.py * sc))
	l.ZIndex = o.z or (math.floor(y) + 10)
	if o.tint then l.ImageColor3 = o.tint end
	if o.alpha then l.ImageTransparency = 1 - o.alpha end
	l.Parent = parent
	return l, s
end

function TL.fish(parent, kind, x, y, row, col, o)
	o = o or {}
	local sh = Art.fishSheet(kind)
	local l = Instance.new("ImageLabel"); l.BackgroundTransparency = 1; l.ResampleMode = Enum.ResamplerMode.Pixelated
	l.ImageContent = Content.fromObject(sh.img); l.ImageRectSize = Vector2.new(sh.F, sh.F); l.ImageRectOffset = Vector2.new(col * sh.F, row * sh.F)
	local sc = o.scale or 1
	l.Size = UDim2.fromOffset(sh.F * sc, sh.F * sc); l.Position = UDim2.fromOffset(math.floor(x - sh.px * sc), math.floor(y - sh.py * sc))
	l.ZIndex = o.z or (math.floor(y) + 10)
	if o.tint then l.ImageColor3 = o.tint end
	l.Parent = parent
	return l
end

-- fisherman sheets (netter, angler, boy, crew) -- explored in the Angler scene
-- fisherman: kind = netter / angler / boy / crew, frame 0-7 (arms swing), anchored at the feet
function TL.man(parent, kind, x, y, frame, o)
	o = o or {}
	local sh = Art.manSheet(kind)
	local sc = o.scale or 1
	local l = Instance.new("ImageLabel"); l.BackgroundTransparency = 1; l.ResampleMode = Enum.ResamplerMode.Pixelated
	l.ImageContent = Content.fromObject(sh.img); l.ImageRectSize = Vector2.new(sh.F, sh.h); l.ImageRectOffset = Vector2.new(frame * sh.F, 0)
	l.Size = UDim2.fromOffset(sh.F * sc, sh.h * sc); l.Position = UDim2.fromOffset(math.floor(x - sh.px * sc), math.floor(y - sh.py * sc))
	l.ZIndex = o.z or (math.floor(y) + 10)
	if o.tint then l.ImageColor3 = o.tint end
	l.Parent = parent
	return l
end

-- bitmap helper + the game's white pointer cursor + a hand-drawn frog (the game's "frog" sprite is the Frog Rock item)
function TL.bitmap(rows, map)
	local c = TL.canvas(#rows[1], #rows)
	for y, row in rows do for x = 1, #row do local col = map[row:sub(x, x)]; if col then put(c, x - 1, y - 1, col) end end end
	return TL.present(c), #rows[1], #rows
end
do
	local ink, white = rgba(30, 20, 26), rgba(255, 255, 255)
	TL.cursorImg, TL.cursorW, TL.cursorH = TL.bitmap({
		"X.............", "XX............", "XWX...........", "XWWX..........", "XWWWX.........", "XWWWWX........", "XWWWWWX.......", "XWWWWWWX......",
		"XWWWWWWWX.....", "XWWWWWWWWX....", "XWWWWWXXXXX...", "XWWXWWX.......", "XWX.XWWX......", "XX..XWWX......", "X....XWWX.....", ".....XWWX.....", "......XX......",
	}, { X = ink, W = white })
	local c = TL.canvas(16, 12)
	local fink, g1, g2, g3, belly, eyeW = rgba(26, 52, 34), rgba(46, 128, 66), rgba(84, 180, 84), rgba(132, 216, 112), rgba(236, 232, 170), rgba(250, 250, 240)
	TL.ellipse(c, 8, 8, 7, 4, fink); TL.ellipse(c, 8, 8, 6, 3, g1); TL.ellipse(c, 8, 7, 5, 2, g2); TL.ellipse(c, 8, 9, 3, 1, belly)
	TL.ellipse(c, 4, 4, 2, 2, fink); TL.ellipse(c, 12, 4, 2, 2, fink); TL.ellipse(c, 4, 4, 1, 1, eyeW); TL.ellipse(c, 12, 4, 1, 1, eyeW)
	put(c, 4, 4, fink); put(c, 12, 4, fink); put(c, 6, 6, g3); put(c, 7, 6, g3); put(c, 10, 6, g3)
	TL.frogImg = TL.present(c)
end
function TL.cursor(parent, x, y, sc, z)
	local l = TL.image(parent, TL.cursorImg, z or 6000, TL.cursorW * sc, TL.cursorH * sc)
	l.Position = UDim2.fromOffset(x, y)
	return l
end
function TL.frog(parent, x, y, o)
	o = o or {}
	local sc = o.scale or 1
	local l = Instance.new("ImageLabel"); l.BackgroundTransparency = 1; l.ResampleMode = Enum.ResamplerMode.Pixelated
	l.ImageContent = Content.fromObject(TL.frogImg); l.Size = UDim2.fromOffset(16 * sc, 12 * sc)
	l.Position = UDim2.fromOffset(math.floor(x - 8 * sc), math.floor(y - 10 * sc))
	l.ZIndex = o.z or (math.floor(y) + 10)
	if o.tint then l.ImageColor3 = o.tint end
	l.Parent = parent
	return l
end

-- shared looks
TL.GOLD = { outline = 3, ink = rgba(44, 26, 30), c1 = rgba(255, 228, 150), hi = rgba(255, 246, 208), c2 = rgba(250, 186, 78), c3 = rgba(234, 140, 52), c4 = rgba(198, 100, 44), lo = rgba(150, 72, 38) }
TL.CREAM = { outline = 1, ink = rgba(14, 44, 52), c1 = rgba(236, 250, 240), hi = rgba(255, 255, 250), c2 = rgba(214, 240, 226), c3 = rgba(190, 226, 210), c4 = rgba(170, 212, 196), lo = rgba(150, 196, 182) }
function TL.ribbon(c, x, y, w, h)
	TL.rect(c, x - 2, y - 2, w + 4, h + 4, rgba(44, 26, 30))
	TL.rect(c, x, y, w, h, rgba(28, 82, 94))
	TL.rect(c, x, y, w, 2, rgba(96, 184, 188))
	TL.rect(c, x, y + h - 3, w, 3, rgba(18, 56, 68))
	TL.rect(c, x + 3, y + 3, w - 6, h - 6, rgba(34, 104, 116))
end
function TL.vignette(w, h, strength, col)
	local vg = TL.canvas(w, h)
	TL.shade(vg, function(x, y)
		local dx, dy = (x - w / 2) / (w / 2), (y - h / 2) / (h / 2)
		local d = math.sqrt(dx * dx * 0.8 + dy * dy)
		local a = math.clamp((d - 0.62) * 0.9, 0, strength or 0.5)
		if a > 0.01 then return rgba(col[1], col[2], col[3], math.floor(a * 255)) end
	end)
	return vg
end

return TL
