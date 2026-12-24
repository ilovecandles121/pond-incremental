--!nocheck
-- Thumbnail 2: PUDDLE -> MOON LAKE. A gold lens holding a tiny puddle, an arrow, and a huge lake with a castle island. Uses the game's real pond-tier names.
local TL = require(script.Parent.Engine)
local rgba = TL.rgba
local P = TL.P

local function copyCircle(src, dst, cx, cy, r)
	local ox, oy = cx - src.w // 2, cy - src.h // 2
	for y = 0, src.h - 1 do
		for x = 0, src.w - 1 do
			local dx, dy = x - src.w // 2, y - src.h // 2
			if dx * dx + dy * dy <= r * r then
				TL.put(dst, ox + x, oy + y, buffer.readu32(src.buf, (y * src.w + x) * 4))
			end
		end
	end
end

return function()
	local W, H = 480, 270
	local stage = TL.stage(W, H)
	local rnd = Random.new(23)

	-- ground and the great lake
	local terr = TL.canvas(W, H)
	TL.grass(terr, 31)
	local lake = TL.blob(345, 176, 236, 112, 12, 0.07)
	TL.water(terr, lake, 41)
	local island = TL.blob(404, 148, 34, 22, 3, 0.12)
	for y = 100, 190 do for x = 350, 460 do
		local d = island.dist(x, y)
		if d < 7 then
			if d < 0 then
				local n = math.noise(x * 0.09, y * 0.09, 5)
				TL.put(terr, x, y, if n > 0.15 then P.g4 elseif n < -0.15 then P.g2 else P.g3)
			elseif d < 2 then TL.put(terr, x, y, TL.W.wet)
			elseif d < 4.5 then TL.put(terr, x, y, if (x + y) % 2 == 0 then TL.W.sandD else TL.W.sand)
			else TL.put(terr, x, y, TL.W.shallow) end
		end
	end end
	for _, r in { { 250, 216, 26, 7 }, { 300, 120, 20, 6 }, { 440, 226, 22, 6 }, { 200, 160, 12, 4 }, { 340, 196, 16, 5 } } do
		TL.ring(terr, r[1], r[2], r[3], r[4], TL.W.foam, 3); TL.ring(terr, r[1], r[2], r[3] * 0.55, r[4] * 0.55, TL.W.shallow, 2)
	end
	local fl = { rgba(228, 74, 74), rgba(248, 208, 80), rgba(246, 240, 214), rgba(150, 170, 255), rgba(246, 150, 190) }
	for i = 1, 220 do
		local x, y = rnd:NextInteger(0, W - 2), rnd:NextInteger(0, H - 2)
		if lake.dist(x, y) > 9 and island.dist(x, y) > 9 then
			local c = fl[rnd:NextInteger(1, #fl)]
			TL.put(terr, x, y, c); TL.put(terr, x + 1, y, c)
		end
	end
	TL.image(stage, TL.present(terr), 1)

	-- scenery: forest on the meadow side, never on the lake, the lens or the headline
	local lensC, lensR = { 94, 152 }, 66
	local function free(x, y, m)
		if lake.dist(x, y) < (m or 12) then return false end
		local dx, dy = x - lensC[1], y - lensC[2]
		if dx * dx + dy * dy < (lensR + 16) ^ 2 then return false end
		if x > 190 and y < 66 and x < 440 then return false end
		return true
	end
	for gy = 12, 262, 19 do
		for gx = -6, 250, 20 do
			local x, y = gx + rnd:NextInteger(-6, 6), gy + rnd:NextInteger(-5, 5)
			local r = rnd:NextInteger(1, 10)
			if free(x, y, 16) and rnd:NextNumber() < (if x < 60 or y < 50 then 0.8 else 0.35) then
				TL.spr(stage, if r <= 4 then "tree0" elseif r <= 7 then "tree1" else "tree2", x, y)
			end
		end
	end
	for _, p in { { 452, 64 }, { 470, 82 }, { 436, 262 } } do TL.spr(stage, "palm", p[1], p[2]) end
	for i = 1, 14 do
		for try = 1, 10 do
			local x, y = rnd:NextInteger(6, 260), rnd:NextInteger(120, 266)
			if free(x, y, 8) then
				TL.spr(stage, ({ "bush", "mushroom", "tallgrass", "flowers0", "flowers2", "stone1" })[rnd:NextInteger(1, 6)], x, y); break
			end
		end
	end
	-- the island: moon castle, palms, lanterns
	TL.spr(stage, "palm", 384, 150); TL.spr(stage, "palm", 430, 156)
	TL.spr(stage, "hall6", 407, 150, { z = 400 })
	TL.spr(stage, "lantern", 388, 160, { z = 410 }); TL.spr(stage, "lantern", 424, 162, { z = 410 })

	-- lake life
	for _, l in { { 232, 124, "lily0" }, { 262, 232, "lily1" }, { 330, 100, "lily2" }, { 200, 204, "lily2" }, { 318, 150, "lily1" }, { 470, 120, "lily2" } } do
		TL.spr(stage, l[3], l[1], l[2])
	end
	TL.frog(stage, 264, 230, { z = 400 }); TL.frog(stage, 332, 98, { z = 400 })
	for _, k in { { "koi", 222, 168, 3, 1 }, { "koi", 290, 190, 5, 4 }, { "koi", 262, 130, 1, 6 }, { "koi", 360, 214, 6, 2 }, { "koi", 440, 184, 4, 3 },
		{ "koi", 200, 236, 0, 5 }, { "koi", 318, 124, 2, 0 }, { "moonkoi", 330, 168, 7, 3 }, { "moonkoi", 250, 208, 2, 7 }, { "moonkoi", 372, 112, 3, 1 },
		{ "koi", 468, 176, 5, 6 }, { "carp", 236, 100, 0, 2 }, { "carp", 292, 248, 4, 5 }, { "koi", 290, 160, 1, 1 }, { "moonkoi", 294, 214, 6, 4 } } do
		TL.fish(stage, k[1], k[2], k[3], k[4], k[5])
	end
	TL.spr(stage, "dragonfly", 300, 84, { z = 900, fw = 11, fi = 1 }); TL.spr(stage, "butterfly", 170, 120, { z = 900, fw = 12, fi = 0 })
	TL.image(stage, TL.present(TL.vignette(W, H, 0.4, { 8, 24, 20 })), 3000)

	-- the lens: a tiny puddle in a gold ring
	local lens = TL.canvas(W, H)
	local inner = TL.canvas(2 * lensR + 2, 2 * lensR + 2)
	TL.grass(inner, 77)
	local puddle = TL.blob(lensR + 2, lensR + 8, 24, 14, 8, 0.12)
	TL.water(inner, puddle, 55)
	local ir = Random.new(5)
	for i = 1, 40 do
		local x, y = ir:NextInteger(6, inner.w - 8), ir:NextInteger(6, inner.h - 8)
		if puddle.dist(x, y) > 8 then local c = fl[ir:NextInteger(1, #fl)]; TL.put(inner, x, y, c); TL.put(inner, x + 1, y, c) end
	end
	copyCircle(inner, lens, lensC[1], lensC[2], lensR)
	for y = lensC[2] - lensR - 9, lensC[2] + lensR + 9 do
		for x = lensC[1] - lensR - 9, lensC[1] + lensR + 9 do
			local d = math.sqrt((x - lensC[1]) ^ 2 + (y - lensC[2]) ^ 2)
			if d > lensR - 1 and d <= lensR + 8 then
				local ang = math.atan2(y - lensC[2], x - lensC[1])
				local lit = math.cos(ang + 2.3)
				local col
				if d <= lensR then col = rgba(44, 26, 30)
				elseif d <= lensR + 1.5 then col = rgba(255, 246, 208)
				elseif d <= lensR + 6.5 then col = if lit > 0.35 then rgba(255, 224, 140) elseif lit > -0.3 then rgba(250, 186, 78) elseif lit > -0.7 then rgba(224, 128, 48) else rgba(176, 88, 40)
				else col = rgba(44, 26, 30) end
				TL.put(lens, x, y, col)
			end
		end
	end
	TL.image(stage, TL.present(lens), 4000)
	-- inside the lens: two minnows, a mushroom
	TL.fish(stage, "minnow", lensC[1] - 6, lensC[2] + 4, 3, 1, { z = 4100 })
	TL.fish(stage, "minnow", lensC[1] + 12, lensC[2] + 12, 6, 4, { z = 4100 })
	TL.spr(stage, "mushroom", lensC[1] - 34, lensC[2] - 16, { z = 4100 }); TL.spr(stage, "tallgrass", lensC[1] + 36, lensC[2] - 8, { z = 4100 })

	-- headline, chips, arrow, mini logo
	local ov = TL.canvas(W, H)
	local big = table.clone(TL.GOLD); big.bold = 2; big.outline = 3
	TL.titleShadow(ov, "MOON LAKE", 198, 14, 5, 7, 3, 3, 5, rgba(8, 28, 36, 120), 2)
	TL.title(ov, "MOON LAKE", 198, 14, 5, 7, big)
	TL.ribbon(ov, lensC[1] - 44, lensC[2] + lensR + 16, 88, 20)
	TL.title(ov, "PUDDLE", lensC[1] - 44 + (88 - TL.textWidth("PUDDLE", 2, 2)) // 2, lensC[2] + lensR + 22, 2, 2, TL.CREAM)
	-- chunky arrow
	local ink, g1, g2, g3 = rgba(44, 26, 30), rgba(255, 232, 150), rgba(250, 186, 78), rgba(214, 120, 46)
	local ax, ay = 168, 150
	local function arrow(off, grow, cols)
		TL.rect(ov, ax - grow, ay - 8 - grow, 40 + grow * 2, 16 + grow * 2, cols[1])
		for i = 0, 24 + grow do
			local hh = math.floor((22 - i) * 0.9) + grow
			if hh >= 0 then TL.rect(ov, ax + 38 + i - grow, ay - hh, 1, hh * 2 + 1, cols[1]) end
		end
	end
	arrow(0, 3, { ink })
	TL.rect(ov, ax, ay - 8, 40, 16, g2)
	for i = 0, 24 do
		local hh = math.floor((22 - i) * 0.9)
		if hh >= 0 then TL.rect(ov, ax + 38 + i, ay - hh, 1, hh * 2 + 1, g2) end
	end
	TL.rect(ov, ax, ay - 8, 40, 4, g1); TL.rect(ov, ax, ay + 4, 40, 4, g3)
	TL.rect(ov, ax + 38, ay - 19, 8, 3, g1)
	-- mini logo bottom right
	local small = table.clone(TL.GOLD); small.bold = 1; small.outline = 2
	TL.titleShadow(ov, "POND", 352, 212, 4, 8, 2, 2, 3, rgba(8, 28, 36, 120), 1)
	TL.title(ov, "POND", 352, 212, 4, 8, small)
	TL.ribbon(ov, 348, 246, 112, 16)
	TL.title(ov, "INCREMENTAL", 348 + (112 - TL.textWidth("INCREMENTAL", 1, 1)) // 2, 251, 1, 1, TL.CREAM)
	TL.image(stage, TL.present(ov), 5000)
	TL.spr(stage, "sparkle", 218, 44, { scale = 2, z = 5100, fw = 7, fi = 1 })
	TL.spr(stage, "sparkle", 462, 30, { scale = 2, z = 5100, fw = 7, fi = 3 })
end
