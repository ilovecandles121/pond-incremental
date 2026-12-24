--!strict
-- A tiny software pixel painter. Everything in the game is drawn with this, then uploaded as an EditableImage.
local AssetService = game:GetService("AssetService")

local Canvas = {}
Canvas.__index = Canvas

export type Canvas = typeof(setmetatable({} :: { w: number, h: number, buf: buffer }, Canvas))

function Canvas.new(w: number, h: number): Canvas
	return setmetatable({ w = w, h = h, buf = buffer.create(w * h * 4) }, Canvas)
end

function Canvas.rgba(r: number, g: number, b: number, a: number?): number
	return bit32.bor(bit32.lshift(a or 255, 24), bit32.lshift(b, 16), bit32.lshift(g, 8), r)
end

function Canvas.hex(s: string, a: number?): number
	local n = tonumber(string.sub(s, 2), 16) or 0
	return Canvas.rgba(bit32.band(bit32.rshift(n, 16), 255), bit32.band(bit32.rshift(n, 8), 255), bit32.band(n, 255), a)
end

function Canvas.unpack(c: number): (number, number, number, number)
	return bit32.band(c, 255), bit32.band(bit32.rshift(c, 8), 255), bit32.band(bit32.rshift(c, 16), 255), bit32.rshift(c, 24)
end

function Canvas.mix(a: number, b: number, t: number): number
	local ar, ag, ab, aa = Canvas.unpack(a)
	local br, bg, bb, ba = Canvas.unpack(b)
	return Canvas.rgba(math.floor(ar + (br - ar) * t + 0.5), math.floor(ag + (bg - ag) * t + 0.5), math.floor(ab + (bb - ab) * t + 0.5), math.floor(aa + (ba - aa) * t + 0.5))
end

function Canvas.set(self: Canvas, x: number, y: number, c: number)
	if x >= 0 and y >= 0 and x < self.w and y < self.h then
		buffer.writeu32(self.buf, (y * self.w + x) * 4, c)
	end
end

function Canvas.get(self: Canvas, x: number, y: number): number
	if x >= 0 and y >= 0 and x < self.w and y < self.h then
		return buffer.readu32(self.buf, (y * self.w + x) * 4)
	end
	return 0
end

-- alpha composite c over what is there
function Canvas.over(self: Canvas, x: number, y: number, c: number)
	local sa = bit32.rshift(c, 24)
	if sa == 255 then self:set(x, y, c) return end
	if sa == 0 then return end
	local d = self:get(x, y)
	local da = bit32.rshift(d, 24)
	if da == 0 then self:set(x, y, c) return end
	local sr, sg, sb = Canvas.unpack(c)
	local dr, dg, db = Canvas.unpack(d)
	local a = sa / 255
	self:set(x, y, Canvas.rgba(math.floor(sr * a + dr * (1 - a) + 0.5), math.floor(sg * a + dg * (1 - a) + 0.5), math.floor(sb * a + db * (1 - a) + 0.5), math.max(da, sa)))
end

function Canvas.rect(self: Canvas, x: number, y: number, w: number, h: number, c: number)
	for yy = y, y + h - 1 do for xx = x, x + w - 1 do self:set(xx, yy, c) end end
end

function Canvas.disc(self: Canvas, cx: number, cy: number, r: number, c: number)
	local ri = math.ceil(r)
	for dy = -ri, ri do
		for dx = -ri, ri do
			if dx * dx + dy * dy <= r * r + r * 0.6 then self:set(cx + dx, cy + dy, c) end
		end
	end
end

function Canvas.ellipse(self: Canvas, cx: number, cy: number, rx: number, ry: number, c: number)
	for dy = -math.ceil(ry), math.ceil(ry) do
		for dx = -math.ceil(rx), math.ceil(rx) do
			if (dx / rx) ^ 2 + (dy / ry) ^ 2 <= 1.05 then self:set(cx + dx, cy + dy, c) end
		end
	end
end

function Canvas.line(self: Canvas, x0: number, y0: number, x1: number, y1: number, c: number)
	local dx, dy = math.abs(x1 - x0), -math.abs(y1 - y0)
	local sx = if x0 < x1 then 1 else -1
	local sy = if y0 < y1 then 1 else -1
	local err = dx + dy
	while true do
		self:set(x0, y0, c)
		if x0 == x1 and y0 == y1 then break end
		local e2 = 2 * err
		if e2 >= dy then err += dy; x0 += sx end
		if e2 <= dx then err += dx; y0 += sy end
	end
end

-- Dark outline around every opaque pixel (4-neighbour)
function Canvas.outline(self: Canvas, c: number)
	local todo = {}
	for y = 0, self.h - 1 do
		for x = 0, self.w - 1 do
			if bit32.rshift(self:get(x, y), 24) == 0 then
				if bit32.rshift(self:get(x - 1, y), 24) > 0 or bit32.rshift(self:get(x + 1, y), 24) > 0
					or bit32.rshift(self:get(x, y - 1), 24) > 0 or bit32.rshift(self:get(x, y + 1), 24) > 0 then
					table.insert(todo, { x, y })
				end
			end
		end
	end
	for _, p in todo do self:set(p[1], p[2], c) end
end

-- Same silhouette, one flat colour (used for hover highlights and shadows)
function Canvas.silhouette(self: Canvas, c: number): Canvas
	local o = Canvas.new(self.w, self.h)
	for y = 0, self.h - 1 do
		for x = 0, self.w - 1 do
			if bit32.rshift(self:get(x, y), 24) > 0 then o:set(x, y, c) end
		end
	end
	return o
end

function Canvas.blit(self: Canvas, src: Canvas, ox: number, oy: number)
	for y = 0, src.h - 1 do
		for x = 0, src.w - 1 do
			self:over(ox + x, oy + y, src:get(x, y))
		end
	end
end

function Canvas.flipX(self: Canvas): Canvas
	local o = Canvas.new(self.w, self.h)
	for y = 0, self.h - 1 do for x = 0, self.w - 1 do o:set(self.w - 1 - x, y, self:get(x, y)) end end
	return o
end

function Canvas.toImage(self: Canvas): EditableImage
	local img = AssetService:CreateEditableImage({ Size = Vector2.new(self.w, self.h) })
	img:WritePixelsBuffer(Vector2.new(0, 0), Vector2.new(self.w, self.h), self.buf)
	return img
end

return Canvas
