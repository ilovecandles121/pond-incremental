--!nocheck
-- Procedural pixel art: fish, people, animals, particles, icons. One shared palette keeps it all looking like one game.
local Canvas = require(script.Parent.Canvas)
local Geo = require(game:GetService("ReplicatedStorage").Shared.Geo)
local IconData = require(game:GetService("ReplicatedStorage").Shared.IconData)

local H = Canvas.hex
local Art = {}
Art.cache = {}
Art.defs = {}

Art.P = {
	ink = H("#1c2b22"), g1 = H("#24592d"), g2 = H("#2f7a37"), g3 = H("#43a047"), g4 = H("#6cc35a"), g5 = H("#95db6e"),
	trunk = H("#6b4429"), trunkL = H("#8d5f3a"), wood = H("#a8744a"), woodD = H("#6f4a2e"), woodDD = H("#4d3020"),
	stone = H("#8d8e8a"), stoneD = H("#5f625f"), stoneL = H("#b8bab2"), moss = H("#5fa84a"),
	thatch = H("#c8a24e"), thatchD = H("#a07f35"), thatchL = H("#e2c36e"), white = H("#f4efe3"), red = H("#c9473a"),
	roof1 = H("#b5503c"), roof2 = H("#8c3a2c"), roofL = H("#d9684f"), blue = H("#4f86c6"), cream = H("#f5e6b8"),
	skin = H("#f0c49a"), skinD = H("#d19b72"), gold = H("#f2b84b"), shadow = Canvas.rgba(10, 40, 30, 70),
}
local P = Art.P

-- registry ----------------------------------------------------------------
function Art.def(name, builder)
	Art.defs[name] = builder
end

-- returns { img, w, h, px, py, canvas }
function Art.get(name)
	local s = Art.cache[name]
	if s then return s end
	local b = Art.defs[name]
	assert(b, "no sprite " .. tostring(name))
	local c, px, py = b()
	s = { img = c:toImage(), w = c.w, h = c.h, px = px or c.w // 2, py = py or c.h, canvas = c }
	Art.cache[name] = s
	return s
end

function Art.fromCanvas(c, px, py)
	return { img = c:toImage(), w = c.w, h = c.h, px = px or c.w // 2, py = py or c.h, canvas = c }
end

-- outlined body + soft ground shadow beneath
function Art.finish(body, shadow, outline)
	body:outline(outline or P.ink)
	local out = Canvas.new(body.w, body.h)
	if shadow then
		for dy = -shadow.ry, shadow.ry do
			for dx = -shadow.rx, shadow.rx do
				if (dx / shadow.rx) ^ 2 + (dy / shadow.ry) ^ 2 <= 1 then out:over(shadow.x + dx, shadow.y + dy, P.shadow) end
			end
		end
	end
	out:blit(body, 0, 0)
	return out
end

-- ---------------------------------------------------------------- icons
Art.iconCache = {}
function Art.icon(name, fill, line)
	local key = name .. "|" .. tostring(fill) .. "|" .. tostring(line)
	local hit = Art.iconCache[key]
	if hit then return hit end
	local data = IconData[name]
	if not data then return nil end
	local c = Canvas.new(16, 16)
	local f = fill or H("#f5e6b8")
	local l = line or H("#2b1a12")
	local y = 0
	for row in string.gmatch(data, "[^|]+") do
		for x = 1, #row do
			local ch = string.sub(row, x, x)
			if ch == "o" then c:set(x - 1, y, f) elseif ch == "#" then c:set(x - 1, y, l) end
		end
		y += 1
	end
	local s = Art.fromCanvas(c, 8, 8)
	Art.iconCache[key] = s
	return s
end

-- ---------------------------------------------------------------- fish
-- Each species is rendered at 16 headings x 4 tail-wag frames from a parametric body, so turning stays clean pixel art.
local function halfWidth(t, W)
	if t < 0.2 then return 0 end
	local s = math.min(1, (t - 0.2) / 0.8)
	return W * (0.22 + 0.78 * math.sin(math.pi * s ^ 1.4))
end

local function darken(c, k) return Canvas.mix(c, H("#10202c"), k) end
local function lighten(c, k) return Canvas.mix(c, H("#ffffff"), k) end

Art.FISHSPEC = {
	minnow = { len = 13, W = 2.7, amp = 1.7, seed = 1,
		body = function(t, vv, hw, u, v)
			local a = math.abs(vv)
			if a < 0.55 then return H("#7ea3a6") end
			if a < hw * 0.45 then return H("#9dbcbb") end
			if a > hw * 0.72 then return H("#e5f2ef") end
			return H("#c4dad6")
		end, fin = H("#a9c6c6"), line = H("#27424a") },
	carp = { len = 17, W = 3.6, amp = 2.0, seed = 2,
		body = function(t, vv, hw, u, v)
			local c = H("#e2a845")
			if (math.floor(u * 0.9) + math.floor(v * 0.9)) % 2 == 0 then c = H("#d19433") end
			if t > 0.82 then c = H("#f0c46c") end
			if math.abs(vv) > hw * 0.8 then c = darken(c, 0.18) end
			return c
		end, fin = H("#d3893a"), line = H("#5a3414") },
	koi = { len = 21, W = 4.2, amp = 2.4, seed = 3,
		body = function(t, vv, hw, u, v)
			local nz = Geo.noise(u * 0.17 + 40, v * 0.2 + 11)
			local c = H("#f8f1e4")
			if nz > 0.66 then c = H("#d6402a") elseif nz > 0.45 then c = H("#f08a3a") end
			if t > 0.86 and t < 0.97 and nz < 0.7 then c = H("#f8f1e4") end
			if Geo.hash(math.floor(u * 1.3) + 90, math.floor(v * 1.3)) % 29 == 0 then c = H("#2b2b33") end
			if math.abs(vv) > hw * 0.84 then c = darken(c, 0.14) end
			return c
		end, fin = H("#f7ddc2"), line = H("#54281a") },
	moonkoi = { len = 22, W = 4.3, amp = 2.5, seed = 4,
		body = function(t, vv, hw, u, v)
			local nz = Geo.noise(u * 0.2 + 7, v * 0.22 + 3)
			local c = H("#d6e6ff")
			if nz > 0.58 then c = H("#8ec2ff") elseif nz < 0.25 then c = H("#eef6ff") end
			if Geo.hash(math.floor(u * 1.4) + 5, math.floor(v * 1.4)) % 17 == 0 then c = H("#ffffff") end
			if math.abs(vv) > hw * 0.84 then c = darken(c, 0.16) end
			return c
		end, fin = H("#b4d8ff"), line = H("#2a3f78") },
}

local HEADINGS, WAGS = 16, 4

local function fishFrame(spec, F, heading, wag)
	local c = Canvas.new(F, F)
	local ang = heading / HEADINGS * math.pi * 2
	local ca, sa = math.cos(ang), math.sin(ang)
	local L, W = spec.len, spec.W
	local cx, cy = (F - 1) / 2, (F - 1) / 2
	local ph = wag / WAGS * math.pi * 2
	for y = 0, F - 1 do
		for x = 0, F - 1 do
			local dx, dy = x - cx, y - cy
			local u = dx * ca + dy * sa
			local v = -dx * sa + dy * ca
			local t = (u + L / 2) / L
			if t >= -0.06 and t <= 1.0 then
				local bend = spec.amp * (1 - math.max(0, math.min(1, t))) ^ 1.7 * math.sin(ph - t * 4.4)
				local vv = v - bend
				local a = math.abs(vv)
				local hw = halfWidth(t, W)
				local col = nil
				if t >= 0.2 then
					if a <= hw then
						col = spec.body(t, vv, hw, u, v)
						if t > 0.84 and t < 0.92 and math.abs(a - hw * 0.62) < 0.55 then col = H("#14161c") end
					elseif t > 0.52 and t < 0.7 then
						-- pectoral fins flutter
						local flap = 0.75 + 0.25 * math.sin(ph * 2 + (if vv > 0 then 0 else 1.6))
						local reach = W * 0.62 * flap * (1 - ((t - 0.6) / 0.1) ^ 2)
						if reach > 0 and a <= hw + reach then col = spec.fin end
					end
				elseif t >= -0.04 then
					-- forked tail fin
					local fw = W * (0.3 + 1.0 * (0.2 - t) / 0.24)
					if a <= fw then
						local notch = (0.06 - t) * W * 2.4
						if not (t < 0.06 and a < notch) then
							col = spec.fin
							if (math.floor(u + 20) + math.floor(v + 20)) % 3 == 0 then col = lighten(col, 0.2) end
						end
					end
				end
				if col then c:set(x, y, col) end
			end
		end
	end
	c:outline(spec.line)
	return c
end

function Art.fishSheet(id)
	local key = "fish:" .. id
	if Art.cache[key] then return Art.cache[key] end
	local spec = Art.FISHSPEC[id]
	local F = math.ceil(spec.len * 1.1 + 8)
	if F % 2 == 1 then F += 1 end
	local sheet = Canvas.new(F * 8, F * 8)
	for h = 0, HEADINGS - 1 do
		for w = 0, WAGS - 1 do
			local idx = h * WAGS + w
			sheet:blit(fishFrame(spec, F, h, w), (idx % 8) * F, (idx // 8) * F)
		end
		if h % 4 == 3 then task.wait() end
	end
	local s = Art.fromCanvas(sheet, F // 2, F // 2)
	s.F = F
	s.shadow = Art.fromCanvas(sheet:silhouette(Canvas.rgba(8, 36, 56, 78)), F // 2, F // 2)
	Art.cache[key] = s
	return s
end

-- ---------------------------------------------------------------- people
local function man(spec, frame, cast)
	local W, Hh = 16, 24
	local c = Canvas.new(W, Hh)
	local sm = spec.small
	local oy = if sm then 4 else 0
	local step = if frame == 1 then 1 else -1
	-- legs
	local legY = oy + 15
	c:rect(5, legY, 2, 6, spec.pants); c:rect(8, legY, 2, 6, spec.pants)
	if not cast then c:rect(5, legY + 4, 2, 2 + (if step > 0 then 0 else 1), spec.pants); c:rect(8, legY + 4, 2, 2 + (if step > 0 then 1 else 0), spec.pants) end
	c:rect(4, legY + 5, 3, 1, spec.boots); c:rect(8, legY + 5, 3, 1, spec.boots)
	-- torso
	c:rect(4, oy + 8, 7, 8, spec.shirt)
	c:rect(4, oy + 8, 7, 2, lighten(spec.shirt, 0.2))
	c:rect(4, oy + 14, 7, 1, darken(spec.shirt, 0.25))
	-- head
	c:disc(7, oy + 5, 3, P.skin)
	c:rect(5, oy + 6, 5, 1, P.skinD)
	c:set(6, oy + 5, P.ink); c:set(9, oy + 5, P.ink)
	-- hat
	if spec.hat == "straw" then
		c:rect(2, oy + 3, 11, 1, spec.hatc); c:rect(4, oy + 1, 7, 2, spec.hatc); c:rect(5, oy + 1, 5, 1, lighten(spec.hatc, 0.25))
	elseif spec.hat == "cap" then
		c:rect(4, oy + 2, 7, 2, spec.hatc); c:rect(10, oy + 3, 3, 1, darken(spec.hatc, 0.2))
	elseif spec.hat == "hood" then
		c:disc(7, oy + 4, 4, spec.hatc); c:disc(7, oy + 5, 2, P.skin); c:set(6, oy + 5, P.ink); c:set(8, oy + 5, P.ink)
	elseif spec.hat == "helm" then
		c:rect(4, oy + 1, 7, 3, spec.hatc); c:rect(3, oy + 3, 9, 1, darken(spec.hatc, 0.25)); c:set(7, oy, P.red)
	end
	-- arms and rod
	local handX, handY = 12, oy + 11
	if cast then
		c:line(10, oy + 9, 13, oy + 7, spec.shirt)
		c:line(3, oy + 9, 2, oy + 12, spec.shirt)
		c:set(13, oy + 7, P.skin)
		c:line(13, oy + 7, 15, oy - 1 + (if frame == 1 then 0 else 1), P.woodD)
	else
		c:line(10, oy + 9, 11, oy + 13, spec.shirt)
		c:line(4, oy + 9, 3, oy + 13, spec.shirt)
		if spec.rod then c:line(12, oy + 12, 15, oy + 3, P.woodD) end
	end
	if spec.net then c:disc(2, oy + 12, 2, H("#c9d8c0")); c:line(3, oy + 13, 4, oy + 10, P.woodD) end
	c:outline(P.ink)
	return c
end

Art.MEN = {
	boy = { small = true, shirt = H("#4a8f5a"), pants = H("#6c5b3c"), boots = P.woodDD, hat = "cap", hatc = H("#d1493c"), rod = true },
	angler = { shirt = H("#3f6fa8"), pants = H("#5a4a38"), boots = P.woodDD, hat = "straw", hatc = H("#e0c068"), rod = true },
	netter = { shirt = H("#6b7a4a"), pants = H("#3a3f35"), boots = P.woodDD, hat = "hood", hatc = H("#53603c"), net = true },
	crew = { shirt = H("#7a2f3a"), pants = H("#2c2c34"), boots = P.ink, hat = "helm", hatc = H("#6f747c"), rod = true },
}

-- sheet: [walk0, walk1, cast0, cast1] facing right, then the same facing left. 16 wide x 24 tall each.
function Art.manSheet(id)
	local key = "man:" .. id
	if Art.cache[key] then return Art.cache[key] end
	local spec = Art.MEN[id]
	local sheet = Canvas.new(16 * 8, 24)
	for i, f in { { 0, false }, { 1, false }, { 0, true }, { 1, true } } do
		local fr = man(spec, f[1], f[2])
		sheet:blit(fr, (i - 1) * 16, 0)
		sheet:blit(fr:flipX(), (i + 3) * 16, 0)
	end
	local s = Art.fromCanvas(sheet, 8, 23)
	s.F = 16
	return s
end

Art.def("dog", function()
	local sheet = Canvas.new(16 * 6, 12)
	local function dog(frame, run)
		local c = Canvas.new(16, 12)
		local b, d = H("#b5834f"), H("#8a5d34")
		c:rect(3, 4, 9, 5, b); c:rect(3, 8, 9, 1, d)
		c:rect(10, 2, 4, 4, b); c:rect(13, 4, 2, 2, d); c:set(12, 3, P.ink); c:rect(10, 1, 2, 2, d)
		local l1 = if frame == 0 then 0 else 1
		c:rect(4, 9, 2, 2 + l1, d); c:rect(9, 9, 2, 3 - l1, d)
		c:rect(2, 3 + frame, 2, 3, d)
		if run then c:rect(5, 9, 2, 2, d) end
		c:set(8, 5, H("#f4efe3")); c:set(7, 5, H("#f4efe3"))
		c:outline(P.ink)
		return c
	end
	for i = 0, 2 do
		local d = dog(i % 2, i == 2)
		sheet:blit(d, i * 16, 0); sheet:blit(d:flipX(), (i + 3) * 16, 0)
	end
	return sheet, 8, 11
end)

-- ---------------------------------------------------------------- critters
Art.def("butterfly", function()
	local cols = { { H("#f08a3a"), H("#ffd27a") }, { H("#f4efe3"), H("#cfe4ff") }, { H("#5b8fd6"), H("#a8d0ff") } }
	local sheet = Canvas.new(8 * 6, 7)
	for v = 0, 2 do
		for f = 0, 1 do
			local c = Canvas.new(8, 7)
			local a, b = cols[v + 1][1], cols[v + 1][2]
			if f == 0 then
				c:rect(0, 1, 3, 3, a); c:rect(5, 1, 3, 3, a); c:rect(1, 4, 2, 2, b); c:rect(5, 4, 2, 2, b); c:set(1, 2, P.ink); c:set(6, 2, P.ink)
			else
				c:rect(2, 1, 2, 4, a); c:rect(4, 1, 2, 4, a); c:set(3, 2, b); c:set(4, 2, b)
			end
			c:rect(3, 2, 2, 4, P.ink)
			sheet:blit(c, (v * 2 + f) * 8, 0)
		end
	end
	return sheet, 4, 4
end)

Art.def("bird", function()
	local sheet = Canvas.new(10 * 8, 9)
	local function bird(pose)
		local c = Canvas.new(10, 9)
		local b, l, w = H("#8a6a4a"), H("#e6d6b2"), H("#5e4630")
		if pose == "fly1" or pose == "fly2" then
			c:rect(3, 3, 5, 3, b); c:rect(7, 2, 2, 2, b); c:set(8, 3, P.ink); c:set(9, 3, H("#f0b040")); c:rect(3, 5, 4, 1, l)
			if pose == "fly1" then c:rect(2, 0, 4, 3, w) else c:rect(2, 6, 4, 3, w) end
		else
			local peck = pose == "peck"
			c:rect(2, 3, 6, 4, b); c:rect(2, 6, 6, 1, l); c:rect(0, 4, 3, 2, w)
			local hx, hy = if peck then 8 else 7, if peck then 5 else 1
			c:rect(hx - 1, hy, 3, 3, b); c:set(hx + 1, hy + 1, P.ink); c:set(hx + 2, hy + 2 - (if peck then 0 else 1), H("#f0b040"))
			c:rect(3, 7, 1, 2, H("#e0a850")); c:rect(6, 7, 1, 2, H("#e0a850"))
		end
		c:outline(P.ink)
		return c
	end
	for i, p in { "stand", "peck", "fly1", "fly2" } do
		local b = bird(p)
		sheet:blit(b, (i - 1) * 10, 0); sheet:blit(b:flipX(), (i + 3) * 10, 0)
	end
	return sheet, 5, 8
end)

Art.def("rabbit", function()
	local sheet = Canvas.new(14 * 4, 12)
	local function rab(hop)
		local c = Canvas.new(14, 12)
		local b, l = H("#cdbba0"), H("#f1e6d2")
		local y = if hop then 0 else 2
		c:rect(3, 4 + y, 7, 5 - (if hop then 1 else 0), b)
		c:rect(9, 3 + y, 4, 4, b); c:rect(9, 0 + y, 1, 4, b); c:rect(11, 0 + y, 1, 4, b); c:set(11, 4 + y, P.ink)
		c:set(10, 1 + y, H("#e8a0a0")); c:rect(1, 6 + y, 2, 2, l)
		c:rect(4, 9 + y - (if hop then 1 else 0), 3, 1, b); c:rect(8, 9 + y - (if hop then 1 else 0), 3, 1, b)
		c:outline(P.ink)
		return c
	end
	for i, hop in { false, true } do
		local r = rab(hop)
		sheet:blit(r, (i - 1) * 14, 0); sheet:blit(r:flipX(), (i + 1) * 14, 0)
	end
	return sheet, 7, 11
end)

Art.def("dragonfly", function()
	local sheet = Canvas.new(11 * 2, 7)
	for f = 0, 1 do
		local c = Canvas.new(11, 7)
		c:rect(1, 3, 9, 1, H("#2f9aa8")); c:set(10, 3, H("#d6402a")); c:set(0, 3, H("#1f6f7a"))
		local wc = Canvas.rgba(190, 240, 246, 200)
		if f == 0 then c:rect(3, 0, 3, 3, wc); c:rect(3, 4, 3, 3, wc) else c:rect(2, 1, 5, 2, wc); c:rect(2, 4, 5, 2, wc) end
		sheet:blit(c, f * 11, 0)
	end
	return sheet, 5, 4
end)

Art.def("glow", function()
	local c = Canvas.new(17, 17)
	for y = 0, 16 do for x = 0, 16 do
		local d = math.sqrt((x - 8) ^ 2 + (y - 8) ^ 2)
		if d < 8 then
			local a = (1 - d / 8) ^ 2
			local q = math.floor(a * 4) / 4
			if q > 0 then c:set(x, y, Canvas.rgba(255, 226, 122, math.floor(q * 150))) end
		end
	end end
	c:set(8, 8, H("#fff6c8"))
	return c, 8, 8
end)

Art.def("cloudshadow", function()
	local c = Canvas.new(110, 60)
	local r = Random.new(9)
	local blobs = {}
	for i = 1, 7 do table.insert(blobs, { 18 + r:NextInteger(0, 74), 16 + r:NextInteger(0, 28), 10 + r:NextInteger(0, 10) }) end
	for y = 0, 59 do for x = 0, 109 do
		local inside = false
		for _, b in blobs do if (x - b[1]) ^ 2 + (y - b[2]) ^ 2 < b[3] ^ 2 then inside = true; break end end
		if inside and (x + y) % 2 == 0 then c:set(x, y, Canvas.rgba(10, 40, 50, 34)) elseif inside then c:set(x, y, Canvas.rgba(10, 40, 50, 20)) end
	end end
	return c, 55, 30
end)

-- ---------------------------------------------------------------- particles
-- concentric dotted rings, radius 2,4,..,40 in an 84px cell grid (5 columns)
Art.def("rings", function()
	local cell = 84
	local c = Canvas.new(cell * 5, cell * 4)
	for i = 1, 20 do
		local r = i * 2
		local ox, oy = ((i - 1) % 5) * cell + cell // 2, ((i - 1) // 5) * cell + cell // 2
		for y = -r - 1, r + 1 do for x = -r - 1, r + 1 do
			local d = math.sqrt(x * x + y * y * 1.18)
			if math.abs(d - r) < 0.62 then c:set(ox + x, oy + y, H("#f1fffa")) end
		end end
	end
	return c, cell // 2, cell // 2
end)

Art.def("sparkle", function()
	local c = Canvas.new(7 * 4, 7)
	local col = H("#fff3b0")
	for f = 0, 3 do
		local ox = f * 7
		local s = ({ 1, 2, 3, 1 })[f + 1]
		c:set(ox + 3, 3, H("#ffffff"))
		for k = 1, s do c:set(ox + 3 + k, 3, col); c:set(ox + 3 - k, 3, col); c:set(ox + 3, 3 + k, col); c:set(ox + 3, 3 - k, col) end
	end
	return c, 3, 3
end)

Art.def("bubble", function()
	local c = Canvas.new(5 * 3, 5)
	for f = 0, 2 do
		local ox, r = f * 5, f
		for y = 0, 4 do for x = 0, 4 do
			local d = math.sqrt((x - 2) ^ 2 + (y - 2) ^ 2)
			if math.abs(d - (1.2 + r * 0.4)) < 0.6 then c:set(ox + x, y, H("#dff8ff")) end
		end end
		c:set(ox + 1, 1, H("#ffffff"))
	end
	return c, 2, 2
end)

Art.def("alert", function()
	local c = Canvas.new(9, 13)
	c:rect(2, 0, 5, 9, P.red); c:rect(3, 1, 3, 7, H("#ffe5d8")); c:rect(4, 1, 1, 5, P.red); c:rect(4, 7, 1, 1, P.red)
	c:rect(3, 10, 3, 3, P.red); c:rect(4, 11, 1, 1, H("#ffe5d8"))
	c:outline(P.ink)
	return c, 4, 12
end)

Art.def("heart", function()
	local c = Canvas.new(7, 6)
	local r = H("#e8697a")
	c:rect(1, 0, 2, 2, r); c:rect(4, 0, 2, 2, r); c:rect(0, 1, 7, 2, r); c:rect(1, 3, 5, 1, r); c:rect(2, 4, 3, 1, r); c:set(3, 5, r)
	c:set(1, 1, H("#ffb3bd"))
	c:outline(P.ink)
	return c, 3, 5
end)

return Art
