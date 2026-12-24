--!nocheck
-- Everything that moves: fish, fishermen, critters, light and little effects.
local RS = game:GetService("ReplicatedStorage")
local Config = require(RS.Shared.Config)
local Geo = require(RS.Shared.Geo)
local Rules = require(RS.Shared.Rules)
local Art = require(script.Parent.Art)
local World = require(script.Parent.World)
local Util = require(script.Parent.Util)

local Entities = {}
local rng = Random.new()
local St
local fishes, crumbs, fx, fishers, critters = {}, {}, {}, {}, {}
local glows = {}
local clouds, fireflies = {}, {}
local cam
local T = 0
local TAU = math.pi * 2
Entities.onNibble = nil
Entities.fishers = fishers

local CAP = { minnow = 22, carp = 14, koi = 9, moonkoi = 7 }

local function mk(class, props, parent)
	local o = Instance.new(class)
	for k, v in props do o[k] = v end
	o.Parent = parent or cam
	return o
end

local function addFx(label, dur, fn)
	table.insert(fx, { l = label, t = 0, d = dur, fn = fn })
end

-- ------------------------------------------------------------ small effects
function Entities.ring(x, y, maxR, dur)
	maxR = math.clamp(math.floor(maxR / 2), 2, 20)
	local s = Art.get("rings")
	local l = mk("ImageLabel", { BackgroundTransparency = 1, ImageContent = Content.fromObject(s.img), ResampleMode = Enum.ResamplerMode.Pixelated,
		Size = UDim2.fromOffset(84, 84), ImageRectSize = Vector2.new(84, 84), ZIndex = 2000, Active = false })
	l.Position = UDim2.fromOffset(math.floor(x - 42), math.floor(y - 42))
	addFx(l, dur or 0.7, function(lab, k)
		local i = math.max(1, math.floor(1 + (maxR - 1) * (1 - (1 - k) ^ 2)))
		lab.ImageRectOffset = Vector2.new(((i - 1) % 5) * 84, ((i - 1) // 5) * 84)
		lab.ImageTransparency = k ^ 1.5 * 0.9
	end)
end

function Entities.sparkle(x, y, drift)
	local s = Art.get("sparkle")
	local l = mk("ImageLabel", { BackgroundTransparency = 1, ImageContent = Content.fromObject(s.img), ResampleMode = Enum.ResamplerMode.Pixelated,
		Size = UDim2.fromOffset(7, 7), ImageRectSize = Vector2.new(7, 7), ZIndex = 2100, Active = false })
	local vx, vy = rng:NextNumber(-8, 8), -(drift or 14) - rng:NextNumber(0, 6)
	addFx(l, 0.55, function(lab, k)
		lab.ImageRectOffset = Vector2.new(math.min(3, math.floor(k * 4)) * 7, 0)
		lab.Position = UDim2.fromOffset(math.floor(x - 3 + vx * k), math.floor(y - 3 + vy * k))
		lab.ImageTransparency = math.max(0, k - 0.6) * 2.5
	end)
end

function Entities.bubble(x, y)
	local s = Art.get("bubble")
	local l = mk("ImageLabel", { BackgroundTransparency = 1, ImageContent = Content.fromObject(s.img), ResampleMode = Enum.ResamplerMode.Pixelated,
		Size = UDim2.fromOffset(5, 5), ImageRectSize = Vector2.new(5, 5), ZIndex = 2050, Active = false })
	addFx(l, 0.9, function(lab, k)
		lab.ImageRectOffset = Vector2.new(math.min(2, math.floor(k * 3)) * 5, 0)
		lab.Position = UDim2.fromOffset(math.floor(x - 2 + math.sin(k * 9) * 1.5), math.floor(y - 2 - k * 7))
		lab.ImageTransparency = k ^ 2
	end)
end

function Entities.float(x, y, text, color, big)
	local l = mk("TextLabel", { BackgroundTransparency = 1, Text = text, Font = Util.FONT, TextSize = big and 9 or 7, TextColor3 = color or Util.C.cream,
		TextStrokeTransparency = 0, TextStrokeColor3 = Util.C.ink, Size = UDim2.fromOffset(90, 12), AnchorPoint = Vector2.new(0.5, 0.5), ZIndex = 2600, Active = false })
	addFx(l, 1.1, function(lab, k)
		lab.Position = UDim2.fromOffset(math.floor(x), math.floor(y - 4 - 16 * (1 - (1 - k) ^ 2)))
		lab.TextTransparency = math.max(0, k - 0.6) * 2.5
		lab.TextStrokeTransparency = math.max(0, k - 0.6) * 2.5
	end)
end

function Entities.tapEffect(x, y, gain)
	Entities.ring(x, y, 12 + rng:NextInteger(0, 6), 0.55)
	if rng:NextNumber() < 0.5 then Entities.sparkle(x + rng:NextNumber(-5, 5), y) end
	if gain then Entities.float(x, y - 4, "+" .. Util.fmt(gain), Util.C.cream) end
	-- a crumb for the fish
	local l = mk("Frame", { BackgroundColor3 = Color3.fromRGB(235, 205, 140), BorderSizePixel = 0, Size = UDim2.fromOffset(2, 2), ZIndex = 12, Active = false })
	l.Position = UDim2.fromOffset(math.floor(x), math.floor(y))
	table.insert(crumbs, { x = x, y = y, l = l, age = 0 })
	if #crumbs > 14 then local c = table.remove(crumbs, 1); c.l:Destroy() end
end

-- ------------------------------------------------------------ fish
local function waterPoint(margin)
	return Geo.randomWaterPoint(World.discs, margin or 6, rng)
end

local function newFish(sp, silent)
	local sheet = Art.fishSheet(sp)
	local x, y = waterPoint(6)
	local f = { sp = sp, sheet = sheet, x = x, y = y, a = rng:NextNumber(0, TAU), spd = rng:NextNumber(7, 11), tx = x, ty = y, wait = 0, ph = rng:NextNumber(0, 10) }
	local F = sheet.F
	local function lab(s, z)
		return mk("ImageLabel", { BackgroundTransparency = 1, ImageContent = Content.fromObject(s.img), ResampleMode = Enum.ResamplerMode.Pixelated,
			Size = UDim2.fromOffset(F, F), ImageRectSize = Vector2.new(F, F), ZIndex = z, Active = false })
	end
	f.shadow = lab(sheet.shadow, 3)
	f.label = lab(sheet, 3)
	f.F = F
	table.insert(fishes, f)
	if not silent then
		Entities.ring(x, y, 20, 0.9); Entities.sparkle(x, y - 2, 10); Entities.sparkle(x + 4, y)
		f.label.ImageTransparency = 1
		f.fade = 0
	end
	return f
end

local function dropFish(f)
	Entities.ring(f.x, f.y, 14, 0.6)
	f.dying = 0
end

function Entities.syncFish(counts, silent)
	for id, cap in CAP do
		local want = math.min(counts[id] or 0, cap)
		local have = 0
		for _, f in fishes do if f.sp == id and not f.dying then have += 1 end end
		while have < want do newFish(id, silent); have += 1 end
		if have > want then
			for _, f in fishes do
				if have <= want then break end
				if f.sp == id and not f.dying then dropFish(f); have -= 1 end
			end
		end
	end
end

local function stepFish(f, dt)
	if f.dying then
		f.dying += dt * 2.5
		f.label.ImageTransparency = f.dying; f.shadow.ImageTransparency = f.dying
		if f.dying >= 1 then f.label:Destroy(); f.shadow:Destroy(); f.gone = true end
		return
	end
	if f.fade then
		f.fade += dt * 1.6
		f.label.ImageTransparency = math.max(0, 1 - f.fade)
		if f.fade >= 1 then f.fade = nil end
	end
	local speed = f.spd
	-- look for crumbs
	local target
	local best = 70 * 70
	for _, c in crumbs do
		local dx, dy = c.x - f.x, c.y - f.y
		local d2 = dx * dx + dy * dy
		if d2 < best then best = d2; target = c end
	end
	if target then
		f.tx, f.ty = target.x, target.y; speed = f.spd * 1.9
		if best < 16 then
			target.eaten = true
			Entities.ring(target.x, target.y, 8, 0.5)
			Entities.bubble(target.x, target.y)
			if Entities.onNibble then Entities.onNibble() end
			f.wait = 0.6
		end
	else
		f.wait -= dt
		local dx, dy = f.tx - f.x, f.ty - f.y
		if dx * dx + dy * dy < 36 or f.wait <= -8 then
			f.tx, f.ty = waterPoint(8)
			f.wait = rng:NextNumber(0, 1.2)
			f.spd = rng:NextNumber(6, 11)
		end
	end
	if f.wait > 0 then speed *= 0.25 end
	local want = math.atan2(f.ty - f.y, f.tx - f.x)
	local diff = (want - f.a + math.pi) % TAU - math.pi
	local turn = 2.6 * dt
	f.a += math.clamp(diff, -turn, turn)
	local nx, ny = f.x + math.cos(f.a) * speed * dt, f.y + math.sin(f.a) * speed * dt
	if Geo.field(World.discs, nx, ny) < 4 then
		f.tx, f.ty = waterPoint(10)
		f.a += 2.4 * dt
	else
		f.x, f.y = nx, ny
	end
	local h = math.floor(((f.a % TAU) / TAU) * 16 + 0.5) % 16
	local w = math.floor((T + f.ph) * (3 + speed * 0.5)) % 4
	local idx = h * 4 + w
	local F = f.F
	local off = Vector2.new((idx % 8) * F, (idx // 8) * F)
	f.label.ImageRectOffset = off; f.shadow.ImageRectOffset = off
	local px, py = math.floor(f.x - F / 2), math.floor(f.y - F / 2)
	f.label.Position = UDim2.fromOffset(px, py)
	f.shadow.Position = UDim2.fromOffset(px + 2, py + 3)
end

-- ------------------------------------------------------------ fishermen
local function nearestWater(x, y)
	local best, bd = nil, 1e9
	for _, d in World.discs do
		local dist = math.sqrt((d.x - x) ^ 2 + (d.y - y) ^ 2) - d.r
		if dist < bd then bd = dist; best = d end
	end
	if not best then return x, y end
	local dx, dy = best.x - x, best.y - y
	local l = math.max(1, math.sqrt(dx * dx + dy * dy))
	local r = math.max(4, best.r - 9)
	return best.x - dx / l * r, best.y - dy / l * r
end

function Entities.addFisher(info)
	local sheet = Art.manSheet(info.t)
	local l = mk("ImageLabel", { BackgroundTransparency = 1, ImageContent = Content.fromObject(sheet.img), ResampleMode = Enum.ResamplerMode.Pixelated,
		Size = UDim2.fromOffset(16, 24), ImageRectSize = Vector2.new(16, 24), Active = false })
	local alert = mk("ImageLabel", { BackgroundTransparency = 1, ImageContent = Content.fromObject(Art.get("alert").img), ResampleMode = Enum.ResamplerMode.Pixelated,
		Size = UDim2.fromOffset(9, 13), Visible = false, ZIndex = 2700, Active = false })
	local barBg = mk("Frame", { BackgroundColor3 = Util.C.ink, BorderSizePixel = 0, Size = UDim2.fromOffset(16, 4), ZIndex = 2700, Active = false })
	local barFill = mk("Frame", { BackgroundColor3 = Util.C.leaf, BorderSizePixel = 0, Position = UDim2.fromOffset(1, 1), Size = UDim2.fromOffset(14, 2), ZIndex = 2701, Active = false }, barBg)
	local line = mk("Frame", { BackgroundColor3 = Color3.fromRGB(240, 240, 230), BorderSizePixel = 0, Size = UDim2.fromOffset(10, 1), AnchorPoint = Vector2.new(0, 0.5), Visible = false, ZIndex = 1900, Active = false })
	local bob = mk("Frame", { BackgroundColor3 = Util.C.red, BorderSizePixel = 0, Size = UDim2.fromOffset(2, 2), Visible = false, ZIndex = 1901, Active = false })
	local f = { id = info.id, t = info.t, x = info.x, y = info.y, tx = info.tx, ty = info.ty, speed = info.speed or 15, p = info.p or 1, label = l, alert = alert,
		barBg = barBg, barFill = barFill, line = line, bob = bob, state = if info.flee then "flee" else "walk", ph = rng:NextNumber(0, 5), harmless = info.harmless }
	f.face = if f.tx >= f.x then 1 else -1
	fishers[info.id] = f
	f.alertT = 2.5
	return f
end

function Entities.fisherAt(wx, wy)
	local best, bd = nil, 1e9
	for id, f in fishers do
		if f.state ~= "flee" or f.scared == nil then
			local dx, dy = wx - f.x, wy - (f.y - 11)
			local d = dx * dx + dy * dy
			if d < 15 * 15 and d < bd then bd = d; best = f end
		end
	end
	return best
end

function Entities.fisherEvent(kind, d)
	local f = fishers[d.id]
	if kind == "fms" and f then
		f.state = "fish"; f.x, f.y = f.tx, f.ty; f.alertT = 2.5
	elseif kind == "fmp" and f then
		f.p = d.p
		if d.hit then f.shake = 0.3; Entities.float(f.x, f.y - 26, "Shoo!", Util.C.gold) end
	elseif kind == "fmf" and f then
		f.state = "flee"; f.scared = d.scared
		local a = math.atan2(f.y - 512, f.x - 512)
		f.tx, f.ty = f.x + math.cos(a) * 600, f.y + math.sin(a) * 600
		f.face = if f.tx >= f.x then 1 else -1
		f.line.Visible = false; f.bob.Visible = false; f.barBg.Visible = false; f.alert.Visible = false
		if d.scared then
			Entities.float(f.x, f.y - 28, "+" .. Util.fmt(d.reward or 0), Util.C.gold, true)
			Entities.sparkle(f.x, f.y - 12); Entities.sparkle(f.x - 5, f.y - 8)
			if (d.pearl or 0) > 0 then Entities.float(f.x, f.y - 38, "+1 pearl", Color3.fromRGB(190, 230, 255), true) end
		end
	elseif kind == "fmc" and f then
		local ex, ey = nearestWater(f.x, f.y)
		if (d.n or 0) > 0 then
			Entities.ring(ex, ey, 16, 0.6); Entities.sparkle(ex, ey)
			Entities.float(ex, ey - 8, "-" .. d.n .. " " .. string.lower(Config.FISH[d.sp].name), Util.C.red, true)
		else
			local why = d.why
			Entities.float(ex, ey - 8, if why == "reeds" then "Hidden!" elseif why == "mist" then "Lost in the mist" else "Nothing", Util.C.cream)
		end
		f.castT = 0.5
	elseif kind == "fmx" and f then
		f.label:Destroy(); f.alert:Destroy(); f.barBg:Destroy(); f.line:Destroy(); f.bob:Destroy()
		fishers[d.id] = nil
	end
end

local function stepFisher(f, dt)
	local sheet = Art.manSheet(f.t)
	local faceOff = if f.face < 0 then 4 else 0
	if f.state == "walk" or f.state == "flee" then
		local dx, dy = f.tx - f.x, f.ty - f.y
		local d = math.max(0.01, math.sqrt(dx * dx + dy * dy))
		local sp = f.speed * (if f.state == "flee" then (if f.scared then 1.8 else 1.1) else 1) * dt
		if d > sp or f.state == "flee" then
			f.x += dx / d * sp; f.y += dy / d * sp
			if math.abs(dx) > 1 then f.face = if dx > 0 then 1 else -1 end
		end
		local fr = math.floor(T * 6 + f.ph) % 2
		f.label.ImageRectOffset = Vector2.new((fr + (if f.face < 0 then 4 else 0)) * 16, 0)
		f.line.Visible = false; f.bob.Visible = false
	else
		local fr = 2 + math.floor(T * 1.5 + f.ph) % 2
		if f.castT then fr = 3; f.castT -= dt; if f.castT <= 0 then f.castT = nil end end
		f.label.ImageRectOffset = Vector2.new((fr + (if f.face < 0 then 4 else 0)) * 16, 0)
		-- the line
		local tipX = f.x + (if f.face > 0 then 7 else -7)
		local tipY = f.y - 23
		local ex, ey = nearestWater(f.x, f.y)
		local dx, dy = ex - tipX, ey - tipY
		f.line.Position = UDim2.fromOffset(math.floor(tipX), math.floor(tipY))
		f.line.Size = UDim2.fromOffset(math.floor(math.sqrt(dx * dx + dy * dy)), 1)
		f.line.Rotation = math.deg(math.atan2(dy, dx))
		f.line.Visible = true
		f.bob.Position = UDim2.fromOffset(math.floor(ex - 1), math.floor(ey - 1 + math.sin(T * 3 + f.ph) * 0.8))
		f.bob.Visible = true
		if math.floor(T * 0.9 + f.ph) % 5 == 0 and (T * 7) % 1 < 0.1 then Entities.bubble(ex, ey) end
	end
	if f.state == "flee" and (f.x - 512) ^ 2 + (f.y - 512) ^ 2 > 330 ^ 2 then
		f.fadeOut = (f.fadeOut or 0) + dt * 1.5
		f.label.ImageTransparency = math.min(1, f.fadeOut)
	end
	local sx = if f.shake and f.shake > 0 then math.floor(math.sin(T * 60) * 1.5) else 0
	if f.shake then f.shake -= dt; if f.shake <= 0 then f.shake = nil end end
	f.label.Position = UDim2.fromOffset(math.floor(f.x - 8) + sx, math.floor(f.y - 23))
	f.label.ZIndex = 10 + math.floor(f.y)
	-- patience bar and alert
	f.barBg.Visible = f.state ~= "flee" and f.p < 0.999
	f.barBg.Position = UDim2.fromOffset(math.floor(f.x - 8), math.floor(f.y - 31))
	f.barFill.Size = UDim2.fromOffset(math.floor(14 * math.clamp(f.p, 0, 1)), 2)
	f.barFill.BackgroundColor3 = if f.p > 0.5 then Util.C.leaf elseif f.p > 0.25 then Util.C.gold else Util.C.red
	if f.alertT and f.alertT > 0 and not f.harmless then
		f.alertT -= dt
		f.alert.Visible = true
		f.alert.Position = UDim2.fromOffset(math.floor(f.x - 4), math.floor(f.y - 46 + math.sin(T * 8) * 1.5))
	else f.alert.Visible = false end
end

-- ------------------------------------------------------------ meadow life
local function meadowPoint(minDist)
	for _ = 1, 20 do
		local x0, y0, x1, y1 = Geo.extents(World.discs)
		local x, y = rng:NextNumber(x0 - 110, x1 + 110), rng:NextNumber(y0 - 90, y1 + 90)
		if Geo.dist(World.discs, x, y) > (minDist or 14) and Geo.inland(x, y, 24) then
			if not (World.hall and (x - World.hall.x) ^ 2 + (y - World.hall.y) ^ 2 < 34 ^ 2) then return x, y end
		end
	end
	return 512, 640
end

local function critter(kind, w, h, frames)
	local s = Art.get(kind)
	local l = mk("ImageLabel", { BackgroundTransparency = 1, ImageContent = Content.fromObject(s.img), ResampleMode = Enum.ResamplerMode.Pixelated,
		Size = UDim2.fromOffset(w, h), ImageRectSize = Vector2.new(w, h), Active = false })
	local c = { kind = kind, l = l, s = s, w = w, h = h, ph = rng:NextNumber(0, 6) }
	table.insert(critters, c)
	return c
end

local function removeCritters(kind)
	for i = #critters, 1, -1 do
		if critters[i].kind == kind then critters[i].l:Destroy(); table.remove(critters, i) end
	end
end

local function setFrame(c, i)
	c.l.ImageRectOffset = Vector2.new(i * c.w, 0)
end

local function stepCritter(c, dt)
	c.t = (c.t or 0) + dt
	if c.kind == "butterfly" then
		if not c.x then c.x, c.y = meadowPoint(10); c.tx, c.ty = c.x, c.y; c.v = rng:NextInteger(0, 2) end
		local dx, dy = c.tx - c.x, c.ty - c.y
		if dx * dx + dy * dy < 16 then
			local fl = nil
			for _, it in World.items do if it.t == "flowers" and rng:NextNumber() < 0.5 then fl = it end end
			if fl then c.tx, c.ty = fl.x + rng:NextNumber(-12, 12), fl.y - 8 + rng:NextNumber(-8, 8) else c.tx, c.ty = meadowPoint(10) end
		end
		local d = math.max(1, math.sqrt(dx * dx + dy * dy))
		c.x += dx / d * 12 * dt; c.y += dy / d * 12 * dt
		setFrame(c, c.v * 2 + math.floor(c.t * 9 + c.ph) % 2)
		local yy = c.y + math.sin(c.t * 3 + c.ph) * 3 - 8
		c.l.Position = UDim2.fromOffset(math.floor(c.x - 4), math.floor(yy - 3)); c.l.ZIndex = 1500
	elseif c.kind == "bird" then
		if not c.x then c.x, c.y = meadowPoint(12); c.state = "idle"; c.timer = rng:NextNumber(1, 4); c.face = 1 end
		if c.state == "fly" then
			local dx, dy = c.tx - c.x, c.ty - c.y
			local d = math.max(1, math.sqrt(dx * dx + dy * dy))
			c.x += dx / d * 55 * dt; c.y += dy / d * 55 * dt
			c.face = if dx >= 0 then 1 else -1
			setFrame(c, 2 + math.floor(c.t * 14) % 2 + (if c.face < 0 then 4 else 0))
			c.lift = math.sin(math.min(1, (c.flown or 0) / math.max(d + (c.flown or 0), 1)) * math.pi) * 10
			c.flown = (c.flown or 0) + 55 * dt
			if d < 3 then c.state = "idle"; c.timer = rng:NextNumber(2, 6); c.lift = 0 end
		else
			c.timer -= dt
			setFrame(c, (if math.floor(c.t * 3 + c.ph) % 4 == 0 then 1 else 0) + (if c.face < 0 then 4 else 0))
			if c.timer <= 0 then c.state = "fly"; c.tx, c.ty = meadowPoint(12); c.flown = 0 end
		end
		c.l.Position = UDim2.fromOffset(math.floor(c.x - 5), math.floor(c.y - 8 - (c.lift or 0)))
		c.l.ZIndex = 10 + math.floor(c.y) + (if c.state == "fly" then 400 else 0)
	elseif c.kind == "rabbit" then
		if not c.x then c.x, c.y = meadowPoint(30); c.state = "idle"; c.timer = rng:NextNumber(1, 5); c.face = 1 end
		if c.state == "hop" then
			local dx, dy = c.tx - c.x, c.ty - c.y
			local d = math.max(1, math.sqrt(dx * dx + dy * dy))
			c.x += dx / d * 22 * dt; c.y += dy / d * 22 * dt
			c.face = if dx >= 0 then 1 else -1
			c.lift = math.abs(math.sin(c.t * 10)) * 3
			setFrame(c, 1 + (if c.face < 0 then 2 else 0))
			if d < 2 then c.state = "idle"; c.timer = rng:NextNumber(2, 6); c.lift = 0 end
		else
			c.timer -= dt
			setFrame(c, (if c.face < 0 then 2 else 0))
			if c.timer <= 0 then
				c.state = "hop"
				local nx, ny = meadowPoint(30)
				c.tx, c.ty = c.x + (nx - c.x) * 0.15, c.y + (ny - c.y) * 0.15
				if Geo.dist(World.discs, c.tx, c.ty) < 14 then c.tx, c.ty = c.x, c.y end
			end
		end
		c.l.Position = UDim2.fromOffset(math.floor(c.x - 7), math.floor(c.y - 11 - (c.lift or 0))); c.l.ZIndex = 10 + math.floor(c.y)
	elseif c.kind == "dragonfly" then
		if not c.cx then c.cx, c.cy = waterPoint(0); c.r = rng:NextNumber(8, 22); c.sp = rng:NextNumber(0.8, 1.6) end
		c.ang = (c.ang or c.ph) + dt * c.sp
		local x = c.cx + math.cos(c.ang) * c.r + math.sin(c.ang * 2.3) * 6
		local y = c.cy + math.sin(c.ang * 1.3) * c.r * 0.6
		setFrame(c, math.floor(c.t * 18) % 2)
		c.l.Position = UDim2.fromOffset(math.floor(x - 5), math.floor(y - 12)); c.l.ZIndex = 1600
		if rng:NextNumber() < dt * 0.05 then c.cx, c.cy = waterPoint(0) end
	end
end

-- keep populations in step with what the player built
local function countOf(t) return (St.counts and St.counts[t]) or 0 end
local function targetPop(kind)
	if kind == "butterfly" then return math.min(14, 2 + countOf("flowers") + (if St.hall >= 2 then 2 else 0)) end
	if kind == "bird" then return math.min(7, 1 + countOf("birdhouse") * 2 + (if St.hall >= 3 then 1 else 0)) end
	if kind == "rabbit" then return math.min(4, 1 + St.hall // 2) end
	if kind == "dragonfly" then return if St.hall >= 2 then math.min(5, 1 + countOf("reeds")) else 0 end
	return 0
end
local DIMS = { butterfly = { 8, 7 }, bird = { 10, 9 }, rabbit = { 14, 12 }, dragonfly = { 11, 7 } }
function Entities.refreshPopulation()
	for kind, d in DIMS do
		local want, have = targetPop(kind), 0
		for _, c in critters do if c.kind == kind then have += 1 end end
		while have < want do critter(kind, d[1], d[2]); have += 1 end
		while have > want do
			for i = #critters, 1, -1 do if critters[i].kind == kind then critters[i].l:Destroy(); table.remove(critters, i); break end end
			have -= 1
		end
	end
end

-- lantern glow, fireflies, cloud shadows
function Entities.refreshGlows()
	for id, g in glows do
		if not World.items[id] then g:Destroy(); glows[id] = nil end
	end
	for id, it in World.items do
		if it.t == "lantern" and not glows[id] then
			local s = Art.get("glow")
			glows[id] = mk("ImageLabel", { BackgroundTransparency = 1, ImageContent = Content.fromObject(s.img), ResampleMode = Enum.ResamplerMode.Pixelated,
				Size = UDim2.fromOffset(51, 51), Position = UDim2.fromOffset(math.floor(it.x - 25), math.floor(it.y - 49)), ZIndex = 3001, Active = false })
		end
	end
end

local function stepAmbient(dt, clock)
	local nk = Rules.nightK(clock)
	for _, g in glows do g.ImageTransparency = 1 - nk * (0.85 + 0.1 * math.sin(T * 4)) end
	local want = if nk > 0.15 then 14 else 0
	while #fireflies < want do
		local s = Art.get("glow")
		local l = mk("ImageLabel", { BackgroundTransparency = 1, ImageContent = Content.fromObject(s.img), ResampleMode = Enum.ResamplerMode.Pixelated,
			Size = UDim2.fromOffset(17, 17), ZIndex = 3002, Active = false })
		local x, y = meadowPoint(8)
		table.insert(fireflies, { l = l, x = x, y = y, ph = rng:NextNumber(0, 6), vx = rng:NextNumber(-4, 4), vy = rng:NextNumber(-3, 3) })
	end
	for i = #fireflies, 1, -1 do
		local f = fireflies[i]
		f.x += (f.vx + math.sin(T * 0.7 + f.ph) * 5) * dt; f.y += (f.vy + math.cos(T * 0.9 + f.ph) * 4) * dt
		f.l.Position = UDim2.fromOffset(math.floor(f.x - 8), math.floor(f.y - 8))
		f.l.ImageTransparency = 1 - nk * (0.5 + 0.5 * math.sin(T * 2.2 + f.ph))
		if nk <= 0.15 then f.l:Destroy(); table.remove(fireflies, i) end
	end
	for _, c in clouds do
		c.x += c.v * dt
		if c.x > 1100 then c.x = -300 end
		c.l.Position = UDim2.fromOffset(math.floor(c.x), math.floor(c.y))
	end
end

-- ------------------------------------------------------------ weather: wind streaks, seasonal drift, bird flocks
local weatherCount = 0
local spawnAcc, streakAcc, flockT = 0, 0, 25
local flocks = {}

local function drift(x, y0, y1, kind)
	local sz, col, speed
	if kind == 4 then sz, col, speed = Vector2.new(2, 2), Color3.fromRGB(255, 255, 255), rng:NextNumber(12, 22)
	elseif kind == 3 then
		sz, speed = Vector2.new(3, 2), rng:NextNumber(10, 18)
		col = ({ Color3.fromRGB(226, 120, 40), Color3.fromRGB(196, 70, 40), Color3.fromRGB(232, 184, 60) })[rng:NextInteger(1, 3)]
	elseif kind == 1 then sz, col, speed = Vector2.new(2, 1), Color3.fromRGB(255, 190, 210), rng:NextNumber(8, 14)
	else sz, col, speed = Vector2.new(1, 1), Color3.fromRGB(255, 255, 235), rng:NextNumber(6, 10) end
	local l = mk("Frame", { BackgroundColor3 = col, BorderSizePixel = 0, Size = UDim2.fromOffset(sz.X, sz.Y), ZIndex = 2700, Active = false })
	local dur = math.min(9, (y1 - y0 + 24) / speed)
	local ph = rng:NextNumber(0, 6)
	weatherCount += 1
	addFx(l, dur, function(lab, k)
		lab.Position = UDim2.fromOffset(math.floor(x + math.sin(k * dur * 1.4 + ph) * 6 + World.gust.dir * (if World.gust.x then 8 else 0) * k), math.floor(y0 - 8 + k * (y1 - y0 + 24)))
		if k > 0.97 then weatherCount -= 1 end
	end)
end

local function newFlock()
	local dir = if rng:NextNumber() < 0.5 then 1 else -1
	local y = rng:NextNumber(160, 820)
	local n = rng:NextInteger(4, 8)
	local s = Art.get("bird")
	local fl = { dir = dir, x = if dir > 0 then -60 else 1084, y = y, birds = {}, speed = rng:NextNumber(52, 70), t = 0 }
	for i = 1, n do
		local row = (i + 1) // 2
		local side = if i % 2 == 0 then 1 else -1
		local l = mk("ImageLabel", { BackgroundTransparency = 1, ImageContent = Content.fromObject(s.img), ResampleMode = Enum.ResamplerMode.Pixelated,
			Size = UDim2.fromOffset(10, 9), ImageRectSize = Vector2.new(10, 9), ZIndex = 2650, Active = false })
		local sh = mk("Frame", { BackgroundColor3 = Color3.new(0, 0, 0), BackgroundTransparency = 0.78, BorderSizePixel = 0, Size = UDim2.fromOffset(8, 3), ZIndex = 5, Active = false })
		table.insert(fl.birds, { l = l, sh = sh, ox = -dir * row * 11, oy = side * row * 6, ph = rng:NextNumber(0, 3) })
	end
	table.insert(flocks, fl)
end

local function stepWeather(dt, clock)
	local x0, y0, x1, y1 = World.visibleRect()
	x0, y0 = math.max(0, x0 - 10), math.max(0, y0 - 6)
	x1, y1 = math.min(1024, x1 + 10), math.min(1024, y1)
	local gust = World.gust
	spawnAcc += dt
	local rate = ({ 2.5, 1.5, 6, 22 })[World.season]
	while spawnAcc > 1 / rate do
		spawnAcc -= 1 / rate
		if weatherCount < 150 and x1 > x0 then drift(rng:NextNumber(x0, x1), y0, y1, World.season) end
	end
	if gust.x then
		streakAcc += dt
		while streakAcc > 0.035 do
			streakAcc -= 0.035
			local sx = gust.x + rng:NextNumber(-70, 70)
			local sy = rng:NextNumber(y0, math.max(y0 + 1, y1))
			local l = mk("Frame", { BackgroundColor3 = Color3.fromRGB(255, 255, 255), BackgroundTransparency = 0.5, BorderSizePixel = 0, Size = UDim2.fromOffset(rng:NextInteger(14, 30), 1), ZIndex = 2680, Active = false })
			addFx(l, 0.55, function(lab, k)
				lab.Position = UDim2.fromOffset(math.floor(sx + gust.dir * 150 * k), math.floor(sy + math.sin(k * 6) * 2))
				lab.BackgroundTransparency = 0.5 + k * 0.5
			end)
		end
	else streakAcc = 0 end

	flockT -= dt
	if flockT <= 0 then flockT = rng:NextNumber(40, 85); newFlock() end
	for i = #flocks, 1, -1 do
		local fl = flocks[i]
		fl.t += dt
		fl.x += fl.dir * fl.speed * dt
		local done = (fl.dir > 0 and fl.x > 1150) or (fl.dir < 0 and fl.x < -130)
		for _, b in fl.birds do
			local bx, by = fl.x + b.ox, fl.y + b.oy + math.sin(fl.t * 1.6 + b.ph) * 3
			local flap = math.floor((fl.t + b.ph) * 7) % 2
			b.l.ImageRectOffset = Vector2.new((2 + flap + (if fl.dir < 0 then 4 else 0)) * 10, 0)
			b.l.Position = UDim2.fromOffset(math.floor(bx - 5), math.floor(by - 4))
			b.sh.Position = UDim2.fromOffset(math.floor(bx - 4), math.floor(by + 34))
			if done then b.l:Destroy(); b.sh:Destroy() end
		end
		if done then table.remove(flocks, i) end
	end
end

-- ------------------------------------------------------------ lifecycle
function Entities.init(state)
	St = state
	cam = World.cam
	for i = 1, 3 do
		local s = Art.get("cloudshadow")
		table.insert(clouds, { x = rng:NextNumber(-200, 1000), y = rng:NextNumber(100, 900), v = rng:NextNumber(3, 6), l = mk("ImageLabel", {
			BackgroundTransparency = 1, ImageContent = Content.fromObject(s.img), ResampleMode = Enum.ResamplerMode.Pixelated,
			Size = UDim2.fromOffset(330, 180), ZIndex = 2500, Active = false }) })
	end
	Entities.syncFish(St.fish, true)
	Entities.refreshPopulation()
	Entities.refreshGlows()
	for _, f in St.fm or {} do Entities.addFisher(f) end
end

function Entities.update(dt, clock)
	T += dt
	for i = #fx, 1, -1 do
		local e = fx[i]
		e.t += dt
		local k = e.t / e.d
		if k >= 1 then e.l:Destroy(); table.remove(fx, i) else e.fn(e.l, k) end
	end
	for i = #fishes, 1, -1 do
		stepFish(fishes[i], dt)
		if fishes[i].gone then table.remove(fishes, i) end
	end
	for i = #crumbs, 1, -1 do
		local c = crumbs[i]
		c.age += dt
		if c.eaten or c.age > 9 then c.l:Destroy(); table.remove(crumbs, i) end
	end
	for _, f in fishers do stepFisher(f, dt) end
	for _, c in critters do stepCritter(c, dt) end
	stepAmbient(dt, clock)
	stepWeather(dt, clock)
end

return Entities
