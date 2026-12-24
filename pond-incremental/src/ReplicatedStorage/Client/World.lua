--!nocheck
-- The island: baked land layer (coast, beach, grass, pond cut out), scrolling sea and pond water, forest, seasons, wind, camera.
local RS = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local Players = game:GetService("Players")
local Config = require(RS.Shared.Config)
local Geo = require(RS.Shared.Geo)
local Rules = require(RS.Shared.Rules)
local Canvas = require(script.Parent.Canvas)
local Art = require(script.Parent.Art)
local Scenery = require(script.Parent.Scenery)
local PondTier = require(script.Parent.PondTier)
local H = Canvas.hex

local W = Config.WORLD
local CX, CY = 512, 512
local TAU = math.pi * 2
local World = {}
World.items = {}
World.insetRight = 0
World.insetBottom = 0
World.discs = {}
World.hall = nil
World.manual = false
World.SEASONS = { "Spring", "Summer", "Autumn", "Winter" }
World.season = 1
World.gust = { x = nil, dir = 1 }
World.COAST = {}

local cam, uiScale, landImg, landBuf, land, water1, water2, overlay, gui, hallLabel
local tiles, cellTone = {}, {}
local tufts, pathPts, flora = {}, {}, {}
local camS, camX, camY, goalS, goalX, goalY = 3, 0, 0, 3, 0, 0
local rng = Random.new()

local function mk(class, props, parent)
	local o = Instance.new(class)
	for k, v in props do o[k] = v end
	o.Parent = parent
	return o
end

-- ------------------------------------------------------------ coastline
local COAST_N = 720
local coast = World.COAST
local minCoast, maxCoast = 1e9, 0
local function buildCoast()
	for i = 0, COAST_N - 1 do
		local a = i / COAST_N * TAU
		local n1 = Geo.noise(2.4 * math.cos(a) + 20, 2.4 * math.sin(a) + 20)
		local n2 = Geo.noise(6 * math.cos(a) + 50, 6 * math.sin(a) + 50)
		local r = 352 + 34 * math.sin(2 * a + 0.9) + 26 * math.sin(3 * a + 2.1) + 16 * math.sin(5 * a + 0.3) + (n1 - 0.5) * 34 + (n2 - 0.5) * 14
		local d1 = math.atan2(math.sin(a - 0.6), math.cos(a - 0.6))
		local d2 = math.atan2(math.sin(a - 3.7), math.cos(a - 3.7))
		local d3 = math.atan2(math.sin(a - 5.3), math.cos(a - 5.3))
		r = r - 70 * math.exp(-(d1 / 0.26) ^ 2) + 64 * math.exp(-(d2 / 0.2) ^ 2) + 48 * math.exp(-(d3 / 0.17) ^ 2)
		r = math.clamp(r, 304, 462)
		coast[i] = r
		minCoast = math.min(minCoast, r); maxCoast = math.max(maxCoast, r)
	end
end
local function coastAt(dx, dy)
	return coast[math.floor((math.atan2(dy, dx) + math.pi) / TAU * COAST_N) % COAST_N]
end
function World.coastRadius(dx, dy) return coastAt(dx, dy) end

-- ------------------------------------------------------------ textures
local function grassTile(shift)
	local c = Canvas.new(64, 64)
	local base, a, b, d
	if shift == 1 then base, a, b, d = H("#4fa046"), H("#499a41"), H("#58aa4c"), H("#3f8c3b")
	elseif shift == 2 then base, a, b, d = H("#64b857"), H("#5eb052"), H("#70c460"), H("#4ea546")
	else base, a, b, d = H("#5aae4e"), H("#53a549"), H("#62b755"), H("#489a42") end
	for y = 0, 63 do
		for x = 0, 63 do
			local n = Geo.hash(x * 7 + 3, y * 13 + 1) % 100
			local col = base
			if n < 22 then col = a elseif n < 34 then col = b end
			if (x // 8 + y // 8) % 2 == 0 and n < 60 then col = if col == base then a else col end
			c:set(x, y, col)
		end
	end
	for i = 1, 30 do
		local x, y = Geo.hash(i, 5) % 64, Geo.hash(i, 9) % 64
		c:set(x, y, d); c:set((x + 1) % 64, (y + 1) % 64, d)
	end
	return c
end

local function waterTiles()
	local t1, t2 = Canvas.new(64, 64), Canvas.new(64, 64)
	local base, lt, dk = H("#3a93cf"), H("#429ed8"), H("#3487c2")
	for y = 0, 63 do for x = 0, 63 do
		local n = Geo.hash(x * 5 + 11, y * 3 + 7) % 100
		t1:set(x, y, if n < 10 then lt elseif n < 14 then dk else base)
	end end
	local r = Random.new(21)
	for i = 1, 16 do
		local x, y, l = r:NextInteger(0, 63), r:NextInteger(0, 63), r:NextInteger(3, 6)
		for k = 0, l do t1:set((x + k) % 64, y, H("#6fc1ea")) end
	end
	for i = 1, 11 do
		local x, y, l = r:NextInteger(0, 63), r:NextInteger(0, 63), r:NextInteger(2, 4)
		for k = 0, l do t2:set((x + k) % 64, y, Canvas.rgba(235, 252, 255, 190)) end
		t2:set((x + 1) % 64, (y + 1) % 64, Canvas.rgba(235, 252, 255, 110))
	end
	for i = 1, 14 do t2:set(r:NextInteger(0, 63), r:NextInteger(0, 63), Canvas.rgba(255, 255, 255, 230)) end
	return t1, t2
end

-- ------------------------------------------------------------ land painting
local SAND, SAND2, SAND3, FOAM = H("#d8c389"), H("#e7d6a0"), H("#cdb67c"), Canvas.rgba(240, 252, 248, 235)
local SH1, SH2, SH3 = Canvas.rgba(150, 228, 236, 70), Canvas.rgba(150, 228, 236, 125), Canvas.rgba(190, 240, 244, 175)
local PSH1, PSH2 = Canvas.rgba(150, 228, 236, 70), Canvas.rgba(150, 228, 236, 125)
local INNER2, OUTER2

local function setPx(x, y, c)
	if x >= 0 and y >= 0 and x < W and y < W then buffer.writeu32(landBuf, (y * W + x) * 4, c) end
end

local function grassAt(x, y)
	local tone = cellTone[bit32.rshift(y, 3) * 128 + bit32.rshift(x, 3)] or 0
	return buffer.readu32(tiles[tone], ((y % 64) * 64 + (x % 64)) * 4)
end

local function edgeFade(x, y)
	return math.min(1, math.min(x, y, W - 1 - x, W - 1 - y) / 200)
end

local function deep(x, y, f)
	local a = math.min(84, (-f - 9) * 5) * edgeFade(x, y)
	if a <= 0 then return 0 end
	if a > 56 or (x + y) % 2 == 0 then return Canvas.rgba(22, 68, 130, math.floor(a / 14) * 14) end
	return 0
end

local function pixelColor(x, y)
	local dx, dy = x + 0.5 - CX, y + 0.5 - CY
	local d2 = dx * dx + dy * dy
	if d2 < INNER2 then return grassAt(x, y) end
	if d2 > OUTER2 then local ea = math.floor(84 * edgeFade(x, y) / 14) * 14; return if ea > 0 then Canvas.rgba(22, 68, 130, ea) else 0 end
	local f = coastAt(dx, dy) - math.sqrt(d2) + (Geo.noise(x / 5, y / 5) - 0.5) * 3
	if f >= 7 then return grassAt(x, y) end
	if f >= 4.5 then return if (x + y * 2) % 3 == 0 then SAND2 else grassAt(x, y) end
	if f >= 2 then return if Geo.hash(x, y) % 7 == 0 then SAND3 else SAND2 end
	if f >= 0 then return SAND end
	if f >= -1.4 then return FOAM end
	if f >= -3.5 then return SH3 end
	if f >= -6 then return SH2 end
	if f >= -9 then return if (x + y) % 2 == 0 then SH1 else 0 end
	return deep(x, y, f)
end

local function paint(x0, y0, x1, y1)
	x0, y0, x1, y1 = math.max(0, x0), math.max(0, y0), math.min(W - 1, x1), math.min(W - 1, y1)
	for y = y0, y1 do for x = x0, x1 do setPx(x, y, pixelColor(x, y)) end end
	for _, t in tufts do
		if t.x >= x0 and t.x <= x1 and t.y >= y0 and t.y <= y1 then
			setPx(t.x, t.y, t.c); if t.c2 then setPx(t.x, t.y - 1, t.c2) end
		end
	end
	for _, p in pathPts do
		if p.x > x0 - 4 and p.x < x1 + 4 and p.y > y0 - 4 and p.y < y1 + 4 then
			for dy = -2, 2 do for dx = -3, 3 do
				if (dx / 3) ^ 2 + (dy / 2) ^ 2 <= 1 and Geo.hash(p.x + dx, p.y + dy) % 5 > 0 then
					local x, y = p.x + dx, p.y + dy
					if x >= x0 and x <= x1 and y >= y0 and y <= y1 then setPx(x, y, if Geo.hash(x, y) % 3 == 0 then H("#b9a272") else H("#c9b27c")) end
				end
			end end
		end
	end
	local discs = World.discs
	for y = y0, y1 do
		for x = x0, x1 do
			local raw = Geo.field(discs, x + 0.5, y + 0.5)
			if raw > -9 then
				local f = raw + (Geo.noise(x / 7, y / 7) - 0.5) * 3.4 + (Geo.noise(x / 3, y / 3) - 0.5) * 1.2
				local c
				if f >= 6 then c = 0
				elseif f >= 3.5 then c = if (x + y) % 2 == 0 then PSH1 else 0
				elseif f >= 2 then c = PSH2
				elseif f >= 0.5 then c = FOAM
				elseif f >= -0.9 then c = SAND
				elseif f >= -2.4 then c = SAND2
				elseif f >= -4.5 and (x + y * 2) % 3 == 0 then c = SAND2 end
				if c then setPx(x, y, c) end
			end
		end
	end
end

local function flush(x0, y0, x1, y1)
	x0, y0, x1, y1 = math.max(0, x0), math.max(0, y0), math.min(W - 1, x1), math.min(W - 1, y1)
	local w, h = x1 - x0 + 1, y1 - y0 + 1
	if w <= 0 or h <= 0 then return end
	local sub = buffer.create(w * h * 4)
	for y = 0, h - 1 do buffer.copy(sub, y * w * 4, landBuf, ((y0 + y) * W + x0) * 4, w * 4) end
	landImg:WritePixelsBuffer(Vector2.new(x0, y0), Vector2.new(w, h), sub)
end

local function repaintDisc(d)
	local m = math.ceil(d.r) + 12
	local x0, y0, x1, y1 = math.floor(d.x) - m, math.floor(d.y) - m, math.floor(d.x) + m, math.floor(d.y) + m
	paint(x0, y0, x1, y1)
	flush(x0, y0, x1, y1)
end

-- ------------------------------------------------------------ sprites
local silCache = {}
function World.silhouette(name)
	local s = silCache[name]
	if not s then
		local base = Art.get(name)
		s = Art.fromCanvas(base.canvas:silhouette(Canvas.rgba(255, 255, 255, 255)), base.px, base.py)
		silCache[name] = s
	end
	return s
end

function World.sprite(name, wx, wy, opts)
	opts = opts or {}
	local s = if opts.sil then World.silhouette(name) else Art.get(name)
	local fw, fh = opts.fw or s.w, opts.fh or s.h
	local l = Instance.new("ImageLabel")
	l.BackgroundTransparency = 1; l.BorderSizePixel = 0
	l.ImageContent = Content.fromObject(s.img)
	l.ResampleMode = Enum.ResamplerMode.Pixelated
	l.Size = UDim2.fromOffset(fw, fh)
	if opts.fw then l.ImageRectSize = Vector2.new(fw, fh); l.ImageRectOffset = Vector2.new((opts.frame or 0) * fw, 0) end
	l.Position = UDim2.fromOffset(math.floor(wx - s.px), math.floor(wy - s.py))
	l.ZIndex = opts.z or (10 + math.floor(wy))
	l.Active = false
	l.Parent = opts.parent or cam
	return l, s
end

function World.place(label, s, wx, wy, z)
	label.Position = UDim2.fromOffset(math.floor(wx - s.px), math.floor(wy - s.py))
	label.ZIndex = z or (10 + math.floor(wy))
end

-- ------------------------------------------------------------ items
function World.addItem(it)
	local key = Scenery.itemKey(it.t, it.v)
	local rec = { id = it.id, t = it.t, x = it.x, y = it.y, v = it.v, key = key }
	if it.t == "reeds" then
		rec.label, rec.s = World.sprite(key, it.x, it.y, { fw = 14, fh = 22, frame = 0 })
		rec.sheet = true
	else
		rec.label, rec.s = World.sprite(key, it.x, it.y)
	end
	rec.w = if rec.sheet then 14 else rec.s.w
	rec.h = if rec.sheet then 22 else rec.s.h
	World.items[it.id] = rec
	return rec
end

function World.moveItem(id, x, y)
	local r = World.items[id]
	if not r then return end
	r.x, r.y = x, y
	World.place(r.label, r.s, x, y)
end

function World.removeItem(id)
	local r = World.items[id]
	if r then r.label:Destroy(); World.items[id] = nil end
end

function World.itemAt(wx, wy)
	local best, by = nil, -1
	for id, r in World.items do
		local x0, y0 = r.x - r.s.px, r.y - r.s.py
		if wx >= x0 and wx <= x0 + r.w and wy >= y0 and wy <= y0 + r.h and r.y > by then best = r; by = r.y end
	end
	return best
end

function World.hallAt(wx, wy)
	local h = World.hall
	if not h then return false end
	local x0, y0 = h.x - h.s.px, h.y - h.s.py
	return wx >= x0 + 6 and wx <= x0 + h.s.w - 6 and wy >= y0 and wy <= y0 + h.s.h
end

-- pond tier looks: water colour, shore stones, dock, lanterns (see PondTier)
function World.setTier(level, animate)
	PondTier.set(level, animate, { cam = cam, w1 = water1, w2 = water2, discs = World.discs })
end

-- smoothly widen every pond disc to the new radii (a tier upgrade)
function World.growTo(radii)
	task.spawn(function()
		local from = {}
		for i, d in World.discs do from[i] = d.r end
		for step = 1, 6 do
			for i, d in World.discs do
				local to = radii[i] or from[i]
				d.r = from[i] + (to - from[i]) * (step / 6)
				repaintDisc(d)
			end
			PondTier.refresh()
			World.refreshFlora(true)
			task.wait(0.18)
		end
	end)
end

function World.setHall(pos, level, animate)
	local first = World.hall == nil
	if hallLabel then hallLabel:Destroy() end
	local l, s = World.sprite("hall" .. level, pos.x, pos.y)
	hallLabel = l
	World.hall = { x = pos.x, y = pos.y, level = level, s = s, label = l }
	if first then
		pathPts = {}
		local best, bd = nil, 1e9
		for _, d in World.discs do
			local dist = math.sqrt((d.x - pos.x) ^ 2 + (d.y - pos.y) ^ 2) - d.r
			if dist < bd then bd = dist; best = d end
		end
		if best then
			local sx, sy = pos.x, pos.y + 2
			local dx, dy = best.x - sx, best.y - sy
			local len = math.sqrt(dx * dx + dy * dy)
			for k = 0, math.max(0, len - best.r + 2), 3 do
				table.insert(pathPts, { x = math.floor(sx + dx / len * k + (Geo.noise(k / 5, 3) - 0.5) * 5), y = math.floor(sy + dy / len * k) })
			end
			local x0, y0 = math.min(sx, best.x) - 30, math.min(sy, best.y) - 30
			local x1, y1 = math.max(sx, best.x) + 30, math.max(sy, best.y) + 30
			paint(x0, y0, x1, y1); flush(x0, y0, x1, y1)
		end
	end
	if animate then
		l.ImageTransparency = 0.9
		TweenService:Create(l, TweenInfo.new(0.5), { ImageTransparency = 0 }):Play()
	end
	World.refreshFlora()
	World.fit(true)
end

-- ------------------------------------------------------------ seasons
local SEA = {
	{ land = Color3.fromRGB(255, 255, 255), tree = Color3.fromRGB(255, 255, 255), water = Color3.fromRGB(255, 255, 255) },
	{ land = Color3.fromRGB(255, 252, 222), tree = Color3.fromRGB(255, 252, 232), water = Color3.fromRGB(255, 255, 255) },
	{ land = Color3.fromRGB(238, 205, 150), tree = Color3.fromRGB(255, 172, 98), water = Color3.fromRGB(232, 234, 244) },
	{ land = Color3.fromRGB(222, 236, 248), tree = Color3.fromRGB(226, 236, 252), water = Color3.fromRGB(214, 232, 248) },
}

function World.seasonOf(clock)
	return math.floor(clock / Config.DAY / 3) % 4 + 1
end

function World.setSeason(i, instant)
	local from = SEA[World.season]
	local to = SEA[i]
	if instant then from = to end
	World.season = i
	local steps = if instant then 1 else 14
	task.spawn(function()
		for s = 1, steps do
			local t = s / steps
			land.ImageColor3 = from.land:Lerp(to.land, t)
			water1.ImageColor3 = from.water:Lerp(to.water, t)
			local tc = from.tree:Lerp(to.tree, t)
			for _, f in flora do if f.tint then f.label.ImageColor3 = tc end end
			if s < steps then task.wait(0.18) end
		end
	end)
end

-- ------------------------------------------------------------ forest and undergrowth
local TREES = { "tree0", "tree1", "tree2" }
-- Plants the water has reached sink into the ground (trees tip over first). Each one waits a tiny, fixed random moment,
-- so a whole shore goes down like a ripple instead of all at once.
local function floraHide(f, animate)
	if f.gone then return end
	f.gone = true
	if f.tween then f.tween:Cancel(); f.tween = nil end
	local l = f.label
	if not animate then l.Visible = false; return end
	local k = 0.12
	local goal = {
		ImageTransparency = 1,
		Size = UDim2.fromOffset(f.w * k, f.h * k),
		Position = UDim2.fromOffset(f.x - f.px * k, f.y - f.py * k),
	}
	if f.kind:sub(1, 4) == "tree" or f.kind == "palm" then goal.Rotation = if Geo.hash(f.y, f.x) % 2 == 0 then 24 else -24 end
	task.delay((Geo.hash(f.x, f.y) % 400) / 1000, function()
		if not f.gone then return end
		local tw = TweenService:Create(l, TweenInfo.new(0.6, Enum.EasingStyle.Back, Enum.EasingDirection.In), goal)
		f.tween = tw
		tw.Completed:Connect(function(state)
			if state == Enum.PlaybackState.Completed and f.gone then l.Visible = false end
		end)
		tw:Play()
	end)
end

local function floraShow(f, animate)
	if not f.gone then return end
	f.gone = false
	if f.tween then f.tween:Cancel(); f.tween = nil end
	local l = f.label
	l.Rotation = 0
	l.Size = UDim2.fromOffset(f.w, f.h)
	l.Position = UDim2.fromOffset(f.bx + f.off, f.by)
	l.Visible = true
	if animate then
		l.ImageTransparency = 1
		TweenService:Create(l, TweenInfo.new(0.4), { ImageTransparency = 0 }):Play()
	else
		l.ImageTransparency = 0
	end
end

function World.refreshFlora(animate)
	for _, f in flora do
		local near = Geo.dist(World.discs, f.x, f.y) < 22
		if not near and World.hall then
			local dx, dy = f.x - World.hall.x, f.y - World.hall.y
			if dx * dx + dy * dy < 46 ^ 2 then near = true end
		end
		if not near then
			for _, r in World.items do
				local dx, dy = f.x - r.x, f.y - r.y
				if dx * dx + dy * dy < 20 ^ 2 then near = true; break end
			end
		end
		if near then floraHide(f, animate) else floraShow(f, animate) end
	end
end

local function buildFlora()
	local r = Random.new(1337)
	local function add(kind, x, y, sway, tint)
		local l, s = World.sprite(kind, x, y)
		table.insert(flora, { x = x, y = y, label = l, kind = kind, ph = r:NextNumber(0, 6), sway = sway, tint = tint ~= false, bx = l.Position.X.Offset, by = l.Position.Y.Offset, off = 0,
			w = s.w, h = s.h, px = s.px, py = s.py, gone = false })
	end
	local function inland(x, y, pad)
		local dx, dy = x - CX, y - CY
		return coastAt(dx, dy) - math.sqrt(dx * dx + dy * dy) > pad
	end
	for g = 1, 15 do
		local a = r:NextNumber(0, TAU)
		local rr = r:NextNumber(130, 300)
		local gx, gy = CX + math.cos(a) * rr, CY + math.sin(a) * rr
		for i = 1, 15 do
			local x, y = gx + r:NextNumber(-42, 42), gy + r:NextNumber(-34, 34)
			if inland(x, y, 22) and math.sqrt((x - CX) ^ 2 + (y - CY) ^ 2) > 70 then add(TREES[r:NextInteger(1, 3)], math.floor(x), math.floor(y), true) end
		end
	end
	for i = 1, 70 do
		local a = r:NextNumber(0, TAU)
		local rr = 90 + 240 * r:NextNumber() ^ 0.5
		local x, y = CX + math.cos(a) * rr, CY + math.sin(a) * rr
		if inland(x, y, 24) then add(TREES[r:NextInteger(1, 3)], math.floor(x), math.floor(y), true) end
	end
	for i = 1, 190 do
		local a = r:NextNumber(0, TAU)
		local rr = 50 + 280 * r:NextNumber() ^ 0.7
		local x, y = CX + math.cos(a) * rr, CY + math.sin(a) * rr
		if inland(x, y, 16) then
			local k = r:NextNumber()
			local kind = if k < 0.3 then "bush" elseif k < 0.55 then "tallgrass" elseif k < 0.68 then "rock" elseif k < 0.78 then "mushroom" elseif k < 0.86 then "stump" elseif k < 0.93 then "log" else "boulder"
			local sw = kind == "bush" or kind == "tallgrass"
			add(kind, math.floor(x), math.floor(y), sw, sw)
		end
	end
	for i = 1, 42 do
		local a = r:NextNumber(0, TAU)
		local c = coastAt(math.cos(a), math.sin(a))
		local rr = c - r:NextNumber(10, 26)
		add("palm", math.floor(CX + math.cos(a) * rr), math.floor(CY + math.sin(a) * rr), true, true)
	end
	for i = 1, 26 do
		local a = r:NextNumber(0, TAU)
		local c = coastAt(math.cos(a), math.sin(a))
		local rr = c - r:NextNumber(3, 12)
		add("shellrock", math.floor(CX + math.cos(a) * rr), math.floor(CY + math.sin(a) * rr), false, false)
	end
end

-- ------------------------------------------------------------ camera: fit, zoom, pan
local ZOOMS = { 1, 1.5, 2, 3, 4, 5, 6, 8 }

local function view()
	local vp = gui.AbsoluteSize
	return vp.X, vp.Y
end

local function minZoom()
	local vx, vy = view()
	return 0.6
end

local function clampPos(s, x, y)
	local vx, vy = view()
	if W * s <= vx then x = (vx - W * s) / 2 else x = math.clamp(x, vx - W * s, 0) end
	if W * s <= vy then y = (vy - W * s) / 2 else y = math.clamp(y, vy - W * s, 0) end
	return x, y
end

local function applyCam()
	uiScale.Scale = camS
	cam.Position = UDim2.fromOffset(math.floor(camX), math.floor(camY))
end

function World.fit(animate, force)
	if World.manual and not force then return end
	local vx, vy = view()
	local x0, y0, x1, y1 = Geo.extents(World.discs)
	local function grow(x, y, r) x0 = math.min(x0, x - r); y0 = math.min(y0, y - r); x1 = math.max(x1, x + r); y1 = math.max(y1, y + r) end
	if World.hall then grow(World.hall.x, World.hall.y - 14, 34) end
	for _, it in World.items do grow(it.x, it.y, 12) end
	x0, y0, x1, y1 = x0 - 40, y0 - 44, x1 + 40, y1 + 34
	local availW, availH = vx - World.insetRight, vy - World.insetBottom - 60
	local s = math.clamp(math.floor(math.min(availW / (x1 - x0), availH / (y1 - y0))), math.ceil(minZoom()), 4)
	local cx, cy = (x0 + x1) / 2, (y0 + y1) / 2
	local px, py = clampPos(s, availW / 2 - cx * s, 60 + availH / 2 - cy * s)
	goalS, goalX, goalY = s, px, py
	if not animate then camS, camX, camY = s, px, py; applyCam() end
end

function World.recenter() World.manual = false; World.fit(true, true) end

function World.panBy(dx, dy)
	World.manual = true
	camX, camY = clampPos(camS, camX + dx, camY + dy)
	goalX, goalY = clampPos(goalS, goalX + dx, goalY + dy)
	applyCam()
end

function World.zoomStep(dir, sx, sy)
	World.manual = true
	local lo = minZoom()
	local list = { lo }
	for _, z in ZOOMS do if z > lo + 0.01 then table.insert(list, z) end end
	local idx = 1
	for i, z in list do if math.abs(z - goalS) < math.abs(list[idx] - goalS) then idx = i end end
	idx = math.clamp(idx + dir, 1, #list)
	local ns = list[idx]
	local vx, vy = view()
	sx = sx or (vx - World.insetRight) / 2; sy = sy or vy / 2
	local wx, wy = (sx - goalX) / goalS, (sy - goalY) / goalS
	goalS = ns
	goalX, goalY = clampPos(ns, sx - wx * ns, sy - wy * ns)
end

function World.zoomPinch(factor, sx, sy)
	World.manual = true
	local ns = math.clamp(camS * factor, minZoom(), 8)
	local wx, wy = (sx - camX) / camS, (sy - camY) / camS
	camS = ns
	camX, camY = clampPos(ns, sx - wx * ns, sy - wy * ns)
	goalS, goalX, goalY = camS, camX, camY
	applyCam()
end

function World.toWorld(sx, sy)
	local p = cam.AbsolutePosition
	local s = uiScale.Scale
	return (sx - p.X) / s, (sy - p.Y) / s
end

function World.toScreen(wx, wy)
	local p = cam.AbsolutePosition
	local s = uiScale.Scale
	return p.X + wx * s, p.Y + wy * s
end

function World.scale() return uiScale.Scale end

function World.visibleRect()
	local vx, vy = view()
	local x0, y0 = World.toWorld(0, 0)
	local x1, y1 = World.toWorld(vx, vy)
	return x0, y0, x1, y1
end

function World.onWater(wx, wy)
	return Geo.field(World.discs, wx, wy) > 1
end

function World.addDisc(d, animate)
	table.insert(World.discs, d)
	repaintDisc(d)
	PondTier.refresh()
	World.refreshFlora(animate)
	World.fit(animate)
end

-- ------------------------------------------------------------ lifecycle
function World.init(snapshot)
	gui = mk("ScreenGui", { Name = "PondWorld", IgnoreGuiInset = true, ScreenInsets = Enum.ScreenInsets.None, ResetOnSpawn = false, DisplayOrder = 0, ZIndexBehavior = Enum.ZIndexBehavior.Sibling }, Players.LocalPlayer:WaitForChild("PlayerGui"))
	World.gui = gui
	mk("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.fromRGB(46, 116, 178), BorderSizePixel = 0, ZIndex = 0 }, gui)
	cam = mk("Frame", { Name = "Cam", Size = UDim2.fromOffset(W, W), BackgroundTransparency = 1, BorderSizePixel = 0 }, gui)
	uiScale = mk("UIScale", { Scale = 3 }, cam)
	World.cam = cam

	World.discs = {}
	for _, d in snapshot.discs do table.insert(World.discs, { x = d.x, y = d.y, r = d.r }) end

	buildCoast()
	INNER2 = (minCoast - 9) ^ 2
	OUTER2 = (maxCoast + 12) ^ 2

	local t1, t2 = waterTiles()
	local i1, i2 = t1:toImage(), t2:toImage()
	local function tileLabel(img, z)
		return mk("ImageLabel", { BackgroundTransparency = 1, BorderSizePixel = 0, ImageContent = Content.fromObject(img), ScaleType = Enum.ScaleType.Tile,
			TileSize = UDim2.fromOffset(64, 64), ResampleMode = Enum.ResamplerMode.Pixelated, Size = UDim2.fromOffset(W + 2048, W + 2048),
			Position = UDim2.fromOffset(-1024, -1024), ZIndex = z, Active = false }, cam)
	end
	water1 = tileLabel(i1, 1)
	water2 = tileLabel(i2, 2)

	for i = 0, 2 do tiles[i] = grassTile(i).buf end
	for cy = 0, 127 do
		for cx = 0, 127 do
			local n = Geo.noise(cx / 6.5 + 3, cy / 6.5 + 9) * 0.7 + Geo.noise(cx / 2.2, cy / 2.2) * 0.3
			cellTone[cy * 128 + cx] = if n > 0.62 then 2 elseif n < 0.36 then 1 else 0
		end
	end

	local r = Random.new(77)
	local flowers = { H("#f4efe3"), H("#ffd24a"), H("#e8697a"), H("#9ec1ff"), H("#c58cf0"), H("#ff9a4a") }
	for i = 1, 650 do
		local a = r:NextNumber(0, TAU)
		local rr = math.sqrt(r:NextNumber()) * (maxCoast + 4)
		local gx, gy = CX + math.cos(a) * rr, CY + math.sin(a) * rr
		if coastAt(gx - CX, gy - CY) - rr > 12 then
			local k = r:NextNumber()
			local fc = flowers[r:NextInteger(1, #flowers)]
			for m = 1, r:NextInteger(3, 7) do
				local t = { x = math.floor(gx + r:NextNumber(-8, 8)), y = math.floor(gy + r:NextNumber(-6, 6)) }
				if k < 0.45 then t.c = if r:NextNumber() < 0.6 then H("#3f9440") else H("#7acb62"); t.c2 = t.c
				elseif k < 0.85 then t.c = fc; t.c2 = if m % 3 == 0 then H("#3a8a3a") else nil
				else t.c = if r:NextNumber() < 0.5 then H("#9a9a92") else H("#b7b7ae") end
				table.insert(tufts, t)
			end
		end
	end
	for i = 1, 220 do
		local a = r:NextNumber(0, TAU)
		local c = coastAt(math.cos(a), math.sin(a))
		local rr = c - r:NextNumber(0.5, 4.5)
		table.insert(tufts, { x = math.floor(CX + math.cos(a) * rr), y = math.floor(CY + math.sin(a) * rr), c = if r:NextNumber() < 0.5 then H("#fff4f4") else H("#f3b8c4") })
	end

	landBuf = buffer.create(W * W * 4)
	for y = 0, W - 1 do
		for x = 0, W - 1 do buffer.writeu32(landBuf, (y * W + x) * 4, pixelColor(x, y)) end
		if y % 20 == 0 then task.wait() end
	end
	for _, t in tufts do setPx(t.x, t.y, t.c); if t.c2 then setPx(t.x, t.y - 1, t.c2) end end
	landImg = game:GetService("AssetService"):CreateEditableImage({ Size = Vector2.new(W, W) })
	local x0, y0, x1, y1 = Geo.extents(World.discs)
	paint(x0 - 14, y0 - 14, x1 + 14, y1 + 14)
	landImg:WritePixelsBuffer(Vector2.new(0, 0), Vector2.new(W, W), landBuf)
	land = mk("ImageLabel", { Name = "Land", BackgroundTransparency = 1, BorderSizePixel = 0, ImageContent = Content.fromObject(landImg),
		ResampleMode = Enum.ResamplerMode.Pixelated, Size = UDim2.fromOffset(W, W), ZIndex = 4, Active = false }, cam)

	overlay = mk("Frame", { Name = "Tint", Size = UDim2.fromOffset(W, W), BackgroundColor3 = Color3.new(1, 1, 1), BackgroundTransparency = 1, BorderSizePixel = 0, ZIndex = 3000, Active = false }, cam)

	buildFlora()
	for _, it in snapshot.items do World.addItem(it) end
	World.setTier(snapshot.hall or 1, false)
	if snapshot.hallPos then World.setHall(snapshot.hallPos, snapshot.hall, false) end
	World.refreshFlora()
	World.season = World.seasonOf(snapshot.clock or Config.START_CLOCK)
	World.setSeason(World.season, true)
	World.fit(false)

	gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(function() World.fit(false) end)
end

local wt, gustT = 0, 14
function World.update(dt, clock)
	wt += dt
	water1.Position = UDim2.fromOffset(-1024 + math.floor((wt * 3) % 64), -1024 + math.floor((wt * 1.2) % 64))
	water2.Position = UDim2.fromOffset(-1024 - math.floor((wt * 6) % 64), -1024 + math.floor((wt * 2.5) % 64))
	water2.ImageTransparency = 0.15 + 0.2 * math.sin(wt * 1.3)
	local r, g, b, a = Rules.tint(clock)
	overlay.BackgroundColor3 = Color3.fromRGB(r, g, b)
	overlay.BackgroundTransparency = 1 - a

	local se = World.seasonOf(clock)
	if se ~= World.season then World.setSeason(se, false) end

	local k = 1 - math.exp(-11 * dt)
	if math.abs(goalS - camS) > 0.003 or math.abs(goalX - camX) > 0.4 or math.abs(goalY - camY) > 0.4 then
		camS += (goalS - camS) * k; camX += (goalX - camX) * k; camY += (goalY - camY) * k
		camX, camY = clampPos(camS, camX, camY)
		applyCam()
	end

	local gust = World.gust
	gustT -= dt
	if not gust.x and gustT <= 0 then
		gust.dir = if rng:NextNumber() < 0.5 then 1 else -1
		gust.x = if gust.dir > 0 then -160 else W + 160
	end
	if gust.x then
		gust.x += gust.dir * 320 * dt
		if gust.x < -240 or gust.x > W + 240 then gust.x = nil; gustT = rng:NextNumber(16, 38) end
	end

	for _, f in flora do
		if f.sway and not f.gone and f.label.Visible then
			local s = math.sin(wt * 1.25 + f.ph) * 0.75
			if gust.x then
				local e = math.exp(-((f.x - gust.x) / 130) ^ 2)
				s += gust.dir * e * (2.6 + math.sin(wt * 11 + f.ph) * 0.8)
			end
			local off = math.floor(s + 0.5)
			if off ~= f.off then
				f.off = off
				f.label.Position = UDim2.fromOffset(f.bx + off, f.label.Position.Y.Offset)
			end
		end
	end

	local swayFrame = math.floor(wt * 1.6) % 2
	for id, it in World.items do
		if it.sheet then
			local f = (swayFrame + id) % 2
			if gust.x and math.abs(it.x - gust.x) < 120 then f = math.floor(wt * 8) % 2 end
			it.label.ImageRectOffset = Vector2.new(f * 14, 0)
		elseif it.t == "lily" and not it.dragging then
			it.label.Position = UDim2.fromOffset(math.floor(it.x - it.s.px), math.floor(it.y - it.s.py + math.sin(wt * 1.1 + id * 1.7) * 0.7 + 0.5))
		end
	end
end

return World
