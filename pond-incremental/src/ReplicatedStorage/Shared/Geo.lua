--!strict
-- Pond geometry shared by server (rules) and client (rendering).
-- The pond is a union of discs; the player sculpts it by placing new discs on the shore.

export type Disc = { x: number, y: number, r: number }

local Geo = {}

-- Positive inside water. The value is how many pixels deep you are.
function Geo.field(discs: { Disc }, x: number, y: number): number
	local best = -1e9
	for _, d in discs do
		local dx, dy = x - d.x, y - d.y
		local v = d.r - math.sqrt(dx * dx + dy * dy)
		if v > best then best = v end
	end
	return best
end

-- Positive outside water: pixels to the nearest shore. Negative inside.
function Geo.dist(discs: { Disc }, x: number, y: number): number
	return -Geo.field(discs, x, y)
end

function Geo.clampToWater(discs: { Disc }, x: number, y: number, margin: number): (number, number)
	if Geo.field(discs, x, y) >= margin then return x, y end
	local bd: Disc? = nil
	local bf = -1e9
	for _, d in discs do
		local f = d.r - math.sqrt((x - d.x) ^ 2 + (y - d.y) ^ 2)
		if f > bf then bf = f; bd = d end
	end
	if not bd then return x, y end
	local dx, dy = x - bd.x, y - bd.y
	local l = math.max(1e-3, math.sqrt(dx * dx + dy * dy))
	local r = math.max(2, bd.r - margin)
	return bd.x + dx / l * r, bd.y + dy / l * r
end

function Geo.randomWaterPoint(discs: { Disc }, margin: number, rng: Random): (number, number)
	local total = 0
	for _, d in discs do total += d.r * d.r end
	for _ = 1, 12 do
		local pick = rng:NextNumber() * total
		local chosen = discs[1]
		for _, d in discs do
			pick -= d.r * d.r
			if pick <= 0 then chosen = d; break end
		end
		local a = rng:NextNumber() * math.pi * 2
		local rr = math.sqrt(rng:NextNumber()) * math.max(1, chosen.r - margin)
		local x, y = chosen.x + math.cos(a) * rr, chosen.y + math.sin(a) * rr
		if Geo.field(discs, x, y) >= margin then return x, y end
	end
	return discs[1].x, discs[1].y
end

function Geo.extents(discs: { Disc }): (number, number, number, number)
	local x0, y0, x1, y1 = 1e9, 1e9, -1e9, -1e9
	for _, d in discs do
		x0 = math.min(x0, d.x - d.r); y0 = math.min(y0, d.y - d.r)
		x1 = math.max(x1, d.x + d.r); y1 = math.max(y1, d.y + d.r)
	end
	return x0, y0, x1, y1
end

-- Cheap deterministic value noise used to roughen shorelines (client only; gameplay ignores it).
function Geo.hash(x: number, y: number): number
	local h = bit32.bxor(bit32.band(x * 374761393 + y * 668265263, 0xFFFFFFFF), 0)
	h = bit32.band(bit32.bxor(h, bit32.rshift(h, 13)) * 1274126177, 0xFFFFFFFF)
	return bit32.bxor(h, bit32.rshift(h, 16))
end

function Geo.noise(x: number, y: number): number
	local ix, iy = math.floor(x), math.floor(y)
	local fx, fy = x - ix, y - iy
	local function v(a: number, b: number): number return (Geo.hash(a, b) % 1000) / 1000 end
	local sx, sy = fx * fx * (3 - 2 * fx), fy * fy * (3 - 2 * fy)
	local top = v(ix, iy) + (v(ix + 1, iy) - v(ix, iy)) * sx
	local bot = v(ix, iy + 1) + (v(ix + 1, iy + 1) - v(ix, iy + 1)) * sx
	return top + (bot - top) * sy
end

-- The player's island: everything built must sit inside this safe radius (the drawn coastline is always outside it).
Geo.CX, Geo.CY, Geo.SAFE = 512, 512, 272
function Geo.inland(x: number, y: number, pad: number?): boolean
	local dx, dy = x - Geo.CX, y - Geo.CY
	local r = Geo.SAFE - (pad or 0)
	return dx * dx + dy * dy <= r * r
end

return Geo
