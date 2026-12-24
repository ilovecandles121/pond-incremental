--!nocheck
-- Hand-built pixel sprites for the meadow: the Hall, every placeable item, and the plants around the pond.
local Canvas = require(script.Parent.Canvas)
local Art = require(script.Parent.Art)
local H = Canvas.hex
local P = Art.P

local Scenery = {}

local function lighten(c, k) return Canvas.mix(c, H("#ffffff"), k) end
local function darken(c, k) return Canvas.mix(c, H("#10202c"), k) end

-- dome shaded from top-left: light, mid, dark
local function dome(c, cx, cy, rx, ry, base)
	local lt, dk = lighten(base, 0.28), darken(base, 0.28)
	for dy = -ry, ry do
		for dx = -rx, rx do
			if (dx / rx) ^ 2 + (dy / ry) ^ 2 <= 1.02 then
				local v = (dx / rx + dy / ry) * 0.5
				c:set(cx + dx, cy + dy, if v < -0.3 then lt elseif v > 0.3 then dk else base)
			end
		end
	end
end

local function def(name, w, h, px, py, shadow, draw)
	Art.def(name, function()
		local body = Canvas.new(w, h)
		draw(body)
		return Art.finish(body, shadow, P.ink), px, py
	end)
end

-- ------------------------------------------------------------ plants & rocks
for v = 0, 1 do
	def("tree" .. v, 36, 46, 18, 44, { x = 18, y = 43, rx = 11, ry = 3 }, function(c)
		c:rect(16, 28, 5, 15, P.trunk); c:rect(16, 28, 2, 15, P.trunkL); c:rect(19, 30, 2, 13, darken(P.trunk, 0.2))
		if v == 0 then
			dome(c, 18, 16, 15, 14, P.g3); dome(c, 10, 22, 9, 8, P.g2); dome(c, 26, 22, 9, 8, P.g2); dome(c, 16, 11, 8, 6, P.g4)
			c:set(12, 8, P.g5); c:set(13, 8, P.g5); c:set(22, 14, P.g5)
		else
			for i = 0, 3 do
				local y, w2 = 6 + i * 8, 6 + i * 3
				for dy = 0, 8 do
					local hw = math.floor(w2 * (dy + 1) / 9) + 2
					c:rect(18 - hw, y + dy, hw * 2, 1, if dy < 3 then P.g3 elseif dy > 6 then P.g1 else P.g2)
					c:set(18 - hw + 1, y + dy, P.g4)
				end
			end
		end
	end)
end

def("bush", 18, 12, 9, 11, { x = 9, y = 10, rx = 7, ry = 2 }, function(c)
	dome(c, 9, 6, 8, 5, P.g3); dome(c, 5, 7, 4, 3, P.g2); dome(c, 13, 7, 4, 3, P.g2)
	c:set(7, 3, P.g5); c:set(11, 5, H("#e8697a")); c:set(5, 6, H("#f4efe3")); c:set(13, 6, H("#e8697a"))
end)

def("rock", 14, 10, 7, 9, { x = 7, y = 8, rx = 6, ry = 2 }, function(c)
	dome(c, 7, 5, 6, 4, P.stone); c:set(4, 3, P.stoneL); c:set(5, 3, P.stoneL); c:set(9, 6, P.moss); c:set(10, 6, P.moss)
end)

def("mushroom", 9, 9, 4, 8, { x = 4, y = 7, rx = 3, ry = 1 }, function(c)
	c:rect(3, 4, 3, 4, P.white); dome(c, 4, 3, 4, 3, P.red); c:set(3, 2, P.white); c:set(6, 3, P.white)
end)

-- ------------------------------------------------------------ placeable items
for v = 0, 2 do
	def("lily" .. v, 20, 14, 10, 7, nil, function(c)
		c:ellipse(10, 7, 8, 5, P.g3)
		c:ellipse(9, 6, 6, 3, P.g4)
		c:line(10, 7, 18, 4, Canvas.rgba(0, 0, 0, 0)) -- keep notch transparent
		for i = 0, 4 do c:set(11 + i, 7 - math.floor(i * 0.5), 0); c:set(11 + i, 8 - math.floor(i * 0.5), 0) end
		c:set(6, 5, P.g5); c:set(7, 5, P.g5)
		if v == 1 then c:disc(7, 6, 2, H("#f6b8c8")); c:set(7, 6, H("#ffe27a")); c:set(6, 5, H("#ffffff"))
		elseif v == 2 then c:disc(12, 8, 1, H("#fff3d6")); c:set(12, 8, H("#ffe27a")) end
	end)
end

-- two sway frames side by side, 14x22 each
Art.def("reeds", function()
	local sheet = Canvas.new(28, 22)
	for f = 0, 1 do
		local c = Canvas.new(14, 22)
		local sway = f
		for i, sx in { 3, 6, 9, 11 } do
			local top = 2 + (i % 3) * 2
			for y = top, 20 do
				local off = if y < top + 6 then sway * (if i % 2 == 0 then 1 else -1) else 0
				c:set(sx + off, y, if y > 14 then P.g1 else P.g3)
			end
			c:rect(sx - 1 + sway * (if i % 2 == 0 then 1 else -1), top, 2, 4, P.trunk)
		end
		c:outline(P.ink)
		sheet:blit(c, f * 14, 0)
	end
	return sheet, 7, 21
end)

def("frog", 20, 16, 10, 15, { x = 10, y = 14, rx = 9, ry = 2 }, function(c)
	dome(c, 10, 10, 9, 5, P.stone)
	c:set(5, 8, P.stoneL); c:set(6, 8, P.stoneL); c:set(14, 11, P.moss); c:set(15, 11, P.moss)
	c:rect(7, 3, 6, 4, H("#58b657")); c:rect(7, 3, 6, 1, H("#8bd472"))
	c:rect(7, 2, 2, 2, H("#8bd472")); c:rect(11, 2, 2, 2, H("#8bd472")); c:set(8, 2, P.ink); c:set(12, 2, P.ink)
	c:rect(8, 6, 4, 1, H("#e8697a"))
end)

for v = 0, 3 do
	local flowerCols = { H("#e8697a"), H("#ffd24a"), H("#8fb8ff"), H("#f4efe3") }
	def("flowers" .. v, 16, 12, 8, 11, { x = 8, y = 10, rx = 7, ry = 2 }, function(c)
		c:ellipse(8, 8, 7, 3, H("#6b4a32")); c:ellipse(8, 7, 6, 2, H("#85603f"))
		for i, p in { { 3, 6 }, { 6, 4 }, { 9, 5 }, { 12, 6 }, { 8, 7 } } do
			local col = flowerCols[(v + i) % 4 + 1]
			c:set(p[1], p[2] + 1, P.g2); c:set(p[1], p[2] + 2, P.g2)
			c:set(p[1], p[2], col); c:set(p[1] - 1, p[2], col); c:set(p[1] + 1, p[2], col); c:set(p[1], p[2] - 1, col)
			c:set(p[1], p[2], H("#ffe27a"))
		end
	end)
end

for v = 0, 2 do
	def("stone" .. v, 16, 12, 8, 11, { x = 8, y = 10, rx = 7, ry = 2 }, function(c)
		if v == 0 then dome(c, 8, 6, 7, 5, P.stone)
		elseif v == 1 then dome(c, 6, 7, 5, 3, P.stone); dome(c, 11, 6, 4, 4, P.stoneD)
		else dome(c, 8, 5, 5, 4, P.stoneL); dome(c, 8, 8, 7, 3, P.stone) end
		for i = 0, 4 do c:set(3 + i * 2, 3 + (i % 2), P.moss) end
	end)
end

def("birdhouse", 16, 26, 8, 25, { x = 8, y = 24, rx = 5, ry = 2 }, function(c)
	c:rect(7, 11, 2, 13, P.trunk)
	c:rect(3, 4, 10, 8, P.wood); c:rect(3, 4, 10, 2, lighten(P.wood, 0.2)); c:rect(3, 10, 10, 2, P.woodD)
	c:rect(7, 6, 3, 3, P.ink)
	for i = 0, 4 do c:rect(2 + i, 3 - i + (if i > 2 then (i - 2) * 2 else 0), 12 - i * 2, 1, P.roof1) end
	c:rect(2, 2, 12, 2, P.roof1); c:rect(3, 1, 10, 1, P.roofL); c:rect(5, 0, 6, 1, P.roof2)
	c:rect(7, 12, 3, 1, P.woodDD)
end)

def("bench", 26, 16, 13, 15, { x = 13, y = 14, rx = 11, ry = 2 }, function(c)
	c:rect(3, 4, 20, 3, P.wood); c:rect(3, 4, 20, 1, lighten(P.wood, 0.25))
	c:rect(2, 3, 2, 10, P.woodD); c:rect(22, 3, 2, 10, P.woodD)
	c:rect(3, 8, 20, 3, P.woodD); c:rect(3, 8, 20, 1, P.wood)
	c:rect(4, 11, 2, 3, P.woodDD); c:rect(20, 11, 2, 3, P.woodDD)
end)

def("lantern", 12, 28, 6, 27, { x = 6, y = 26, rx = 4, ry = 1 }, function(c)
	c:rect(5, 9, 2, 17, P.woodDD); c:rect(4, 24, 4, 2, P.woodD)
	c:rect(2, 3, 8, 8, P.woodD); c:rect(3, 4, 6, 6, H("#ffe27a")); c:rect(4, 5, 4, 3, H("#fff6c8"))
	c:rect(1, 2, 10, 2, P.roof2); c:rect(3, 0, 6, 2, P.roof1)
end)

def("willow", 60, 60, 30, 58, { x = 30, y = 56, rx = 16, ry = 3 }, function(c)
	c:rect(27, 26, 7, 30, P.trunk); c:rect(27, 26, 3, 30, P.trunkL)
	c:rect(24, 52, 13, 4, P.trunk)
	dome(c, 30, 16, 26, 14, P.g2); dome(c, 18, 20, 12, 10, P.g3); dome(c, 42, 20, 12, 10, P.g3); dome(c, 30, 10, 14, 7, P.g4)
	local r = Random.new(5)
	for i = 0, 17 do
		local x = 6 + i * 2 + r:NextInteger(0, 1)
		local len = 14 + r:NextInteger(0, 18)
		for y = 20, 20 + len do c:set(x, y, if y % 4 == 0 then P.g4 else P.g3) end
	end
end)

def("fence", 14, 14, 7, 13, { x = 7, y = 12, rx = 6, ry = 1 }, function(c)
	c:rect(0, 4, 14, 2, P.wood); c:rect(0, 8, 14, 2, P.wood)
	c:rect(0, 4, 14, 1, lighten(P.wood, 0.25)); c:rect(0, 8, 14, 1, lighten(P.wood, 0.25))
	c:rect(5, 1, 4, 12, P.woodD); c:rect(5, 1, 4, 1, lighten(P.woodD, 0.3)); c:rect(5, 1, 1, 12, P.wood)
end)

def("scarecrow", 22, 32, 11, 31, { x = 11, y = 30, rx = 6, ry = 2 }, function(c)
	c:rect(10, 8, 2, 22, P.woodD); c:rect(2, 12, 18, 2, P.woodD)
	c:rect(6, 12, 10, 9, H("#c9473a")); c:rect(6, 12, 10, 2, lighten(H("#c9473a"), 0.25)); c:rect(8, 17, 3, 3, H("#e8c26a"))
	c:rect(1, 13, 3, 2, P.thatch); c:rect(18, 13, 3, 2, P.thatch); c:rect(2, 15, 1, 2, P.thatchL); c:rect(19, 15, 1, 2, P.thatchL)
	c:disc(11, 7, 4, P.thatchL); c:set(9, 6, P.ink); c:set(13, 6, P.ink); c:rect(9, 9, 5, 1, P.ink)
	c:rect(5, 4, 13, 2, P.thatchD); c:rect(8, 0, 7, 4, P.thatchD); c:rect(8, 0, 7, 1, P.thatch)
end)

def("tower", 28, 58, 14, 57, { x = 14, y = 55, rx = 12, ry = 3 }, function(c)
	c:rect(7, 24, 14, 31, P.wood); c:rect(7, 24, 3, 31, lighten(P.wood, 0.2)); c:rect(18, 24, 3, 31, P.woodD)
	for y = 28, 52, 6 do c:rect(7, y, 14, 1, P.woodD) end
	c:line(7, 26, 21, 54, P.woodD); c:line(21, 26, 7, 54, P.woodD)
	c:rect(3, 20, 22, 5, P.woodD); c:rect(3, 20, 22, 1, P.wood)
	for x = 4, 22, 4 do c:rect(x, 12, 2, 8, P.wood) end
	c:rect(3, 12, 22, 2, P.woodD); c:rect(3, 18, 22, 2, P.woodD)
	c:rect(2, 6, 24, 6, P.roof1); c:rect(2, 6, 24, 2, P.roofL); c:rect(5, 3, 18, 3, P.roof1); c:rect(10, 0, 8, 3, P.roof2)
	c:rect(12, 14, 4, 4, H("#ffe27a"))
end)

def("doghouse", 28, 24, 14, 23, { x = 14, y = 22, rx = 12, ry = 2 }, function(c)
	c:rect(4, 10, 20, 12, P.wood); c:rect(4, 10, 20, 2, lighten(P.wood, 0.2)); c:rect(4, 20, 20, 2, P.woodD)
	for i = 0, 5 do c:rect(2 + i, 9 - i, 24 - i * 2, 1, P.roof1) end
	c:rect(2, 4, 24, 5, P.roof1); c:rect(3, 3, 22, 1, P.roofL); c:rect(8, 2, 12, 1, P.roof2)
	c:rect(9, 13, 10, 9, P.ink)
	c:rect(11, 15, 6, 7, H("#b9854f")); c:rect(10, 14, 2, 3, H("#7a5230")); c:rect(16, 14, 2, 3, H("#7a5230"))
	c:set(12, 17, P.ink); c:set(15, 17, P.ink); c:rect(13, 19, 2, 1, P.ink)
	c:rect(5, 21, 2, 2, P.stoneD)
end)

-- ------------------------------------------------------------ the Hall, six levels
local function hall(level)
	local W, Hh = 64, 62
	local body = Canvas.new(W, Hh)
	local cx = 32
	local wallW = 22 + level * 3
	local wallH = 14 + math.min(level, 4) * 2
	local base = Hh - 6
	local wall = if level >= 5 then P.stoneL elseif level >= 3 then P.wood else P.thatch
	local wallD = if level >= 5 then P.stone else if level >= 3 then P.woodD else P.thatchD
	-- walls
	body:rect(cx - wallW // 2, base - wallH, wallW, wallH, wall)
	body:rect(cx - wallW // 2, base - wallH, wallW, 2, lighten(wall, 0.25))
	body:rect(cx - wallW // 2, base - 2, wallW, 2, wallD)
	if level >= 3 and level < 5 then for y = base - wallH + 3, base - 3, 4 do body:rect(cx - wallW // 2, y, wallW, 1, wallD) end end
	if level >= 5 then for y = base - wallH + 3, base - 3, 4 do for x = cx - wallW // 2 + ((y // 4) % 2) * 3, cx + wallW // 2 - 1, 6 do body:set(x, y, wallD) end end end
	-- roof
	local roof, roofL, roofD = P.thatchL, H("#f0d98a"), P.thatchD
	if level >= 2 then roof, roofL, roofD = P.roof1, P.roofL, P.roof2 end
	if level == 6 then roof, roofL, roofD = H("#4a5fb0"), H("#7a8fe0"), H("#2f3d82") end
	local roofH = 12 + level
	local ry0 = base - wallH
	for i = 0, roofH - 1 do
		local hw = wallW // 2 + 3 - math.floor(i * (wallW // 2 + 3) / (roofH + 1))
		body:rect(cx - hw, ry0 - i - 1, hw * 2, 1, if i % 3 == 2 then roofD else roof)
		body:set(cx - hw, ry0 - i - 1, roofL)
	end
	body:rect(cx - wallW // 2 - 3, ry0 - 1, wallW + 6, 2, roofD)
	-- door and windows
	body:rect(cx - 3, base - 9, 6, 9, P.woodDD); body:rect(cx - 3, base - 9, 6, 1, P.woodD); body:set(cx + 1, base - 4, P.gold)
	if level >= 2 then
		local wx = cx - wallW // 2 + 3
		body:rect(wx, base - wallH + 4, 4, 4, H("#ffe9a8")); body:rect(wx + wallW - 10, base - wallH + 4, 4, 4, H("#ffe9a8"))
		body:rect(wx + 1, base - wallH + 4, 1, 4, P.woodD); body:rect(wx + wallW - 9, base - wallH + 4, 1, 4, P.woodD)
	end
	-- chimney
	if level >= 2 then
		body:rect(cx + wallW // 4, ry0 - roofH - 1, 5, 9, P.stoneD); body:rect(cx + wallW // 4, ry0 - roofH - 1, 5, 2, P.stone)
	end
	-- flag / tower / crest
	if level >= 4 then
		local tx = cx - wallW // 2 - 4
		body:rect(tx, base - wallH - 6, 7, wallH + 6, P.stone); body:rect(tx, base - wallH - 6, 2, wallH + 6, P.stoneL)
		body:rect(tx - 1, base - wallH - 11, 9, 5, P.roof1); body:rect(tx + 1, base - wallH - 14, 5, 3, P.roof2)
		body:rect(tx + 3, base - wallH - 20, 1, 6, P.woodDD); body:rect(tx + 4, base - wallH - 20, 4, 3, P.red)
	end
	if level >= 5 then
		local tx = cx + wallW // 2 - 3
		body:rect(tx, base - wallH - 4, 7, wallH + 4, P.stone); body:rect(tx, base - wallH - 4, 2, wallH + 4, P.stoneL)
		body:rect(tx - 1, base - wallH - 9, 9, 5, P.roof1)
	end
	if level == 6 then
		body:disc(cx, ry0 - roofH + 5, 3, H("#f4efe3")); body:disc(cx + 1, ry0 - roofH + 4, 3, roof)
		body:set(cx - 3, ry0 - roofH + 7, H("#fff6c8"))
	end
	-- porch / dock for level 3+
	if level >= 3 then
		body:rect(cx - 8, base, 16, 2, P.woodD); body:rect(cx - 8, base, 16, 1, P.wood)
	end
	local out = Art.finish(body, { x = cx, y = Hh - 4, rx = wallW // 2 + 8, ry = 4 }, P.ink)
	return out, cx, Hh - 2
end
for l = 1, 6 do Art.def("hall" .. l, function() return hall(l) end) end

-- more of the island's character
def("tree2", 34, 46, 17, 44, { x = 17, y = 43, rx = 9, ry = 3 }, function(c)
	-- birch: pale trunk, light airy crown
	c:rect(15, 22, 4, 21, H("#e9e4d6")); c:rect(15, 22, 1, 21, H("#fffaf0")); c:rect(18, 24, 1, 19, H("#bdb7a5"))
	for y = 26, 40, 5 do c:rect(15, y, 3, 1, P.ink) end
	dome(c, 17, 13, 12, 11, H("#7fc05a")); dome(c, 10, 18, 7, 6, H("#69b04d")); dome(c, 24, 18, 7, 6, H("#69b04d")); dome(c, 15, 8, 6, 4, H("#a6dc78"))
	c:set(11, 12, H("#d4f3a0")); c:set(21, 16, H("#d4f3a0"))
end)

def("palm", 36, 48, 18, 46, { x = 18, y = 45, rx = 8, ry = 2 }, function(c)
	for i = 0, 22 do c:rect(17 + math.floor(math.sin(i * 0.15) * 3), 44 - math.floor(i * 1.5), 3, 2, if i % 4 == 0 then P.trunk else P.trunkL) end
	local tx, ty = 18 + math.floor(math.sin(22 * 0.15) * 3), 12
	for _, d in { { -14, 6 }, { 14, 6 }, { -10, -1 }, { 10, -1 }, { 0, -6 }, { -16, 12 }, { 16, 12 } } do
		c:line(tx + 1, ty, tx + 1 + d[1], ty + d[2], P.g3); c:line(tx + 1, ty + 1, tx + 1 + d[1], ty + d[2] + 1, P.g2)
		c:line(tx + 1, ty - 1, tx + 1 + d[1], ty + d[2] - 1, P.g4)
	end
	c:disc(tx, ty + 2, 1, P.woodD); c:disc(tx + 3, ty + 2, 1, P.woodD)
end)

def("stump", 14, 12, 7, 11, { x = 7, y = 10, rx = 6, ry = 2 }, function(c)
	c:rect(2, 4, 10, 7, P.trunk); c:rect(2, 4, 3, 7, P.trunkL); c:ellipse(7, 4, 5, 2, P.wood); c:ellipse(7, 4, 2, 1, P.woodD)
	c:set(11, 8, P.moss); c:set(10, 9, P.moss)
end)

def("log", 26, 12, 13, 11, { x = 13, y = 10, rx = 11, ry = 2 }, function(c)
	c:rect(2, 3, 22, 7, P.trunk); c:rect(2, 3, 22, 2, P.trunkL); c:rect(2, 9, 22, 1, darken(P.trunk, 0.25))
	c:ellipse(3, 6, 2, 3, P.wood); c:set(3, 6, P.woodD); c:set(8, 5, P.moss); c:set(9, 5, P.moss); c:set(15, 4, P.moss)
end)

def("boulder", 28, 20, 14, 19, { x = 14, y = 18, rx = 12, ry = 2 }, function(c)
	dome(c, 14, 10, 12, 8, P.stone); dome(c, 9, 12, 6, 5, P.stoneD); dome(c, 19, 9, 6, 5, P.stoneL)
	c:rect(5, 4, 5, 1, P.moss); c:rect(6, 3, 3, 1, P.moss); c:set(20, 5, P.moss)
end)

def("tallgrass", 12, 12, 6, 11, nil, function(c)
	for i, x in { 2, 4, 6, 8, 10 } do
		for y = 11 - (3 + i % 3 * 2), 10 do c:set(x + (if y < 6 then i % 2 else 0), y, if y < 6 then P.g4 else P.g3) end
	end
	c:set(6, 3, H("#ffd24a")); c:set(3, 4, H("#f4efe3"))
end)

def("shellrock", 16, 10, 8, 9, { x = 8, y = 8, rx = 6, ry = 1 }, function(c)
	dome(c, 8, 5, 6, 3, H("#a9a79e")); dome(c, 11, 4, 3, 2, H("#bdbab0"))
	c:set(4, 3, H("#f6c6cf")); c:set(5, 3, H("#fff0f0"))
end)

-- ------------------------------------------------------------ lookup
function Scenery.itemKey(t, v)
	v = v or 0
	if t == "lily" then return "lily" .. (v % 3)
	elseif t == "flowers" then return "flowers" .. (v % 4)
	elseif t == "stone" then return "stone" .. (v % 3)
	elseif t == "frog" then return "frog"
	end
	return t
end

return Scenery
