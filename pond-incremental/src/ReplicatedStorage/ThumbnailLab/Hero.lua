--!nocheck
-- Thumbnail 1: HERO. Big chunky logo over a forest-ringed pond full of koi, with a tap-the-water moment.
local TL = require(script.Parent.Engine)
local rgba = TL.rgba
return function()
	local W, H = 480, 270
	local stage = TL.stage(W, H)
	local terr = TL.canvas(W, H)
	TL.grass(terr, 11)
	local pond = TL.blob(240, 210, 212, 62, 5, 0.09)
	TL.water(terr, pond, 21)
	local rnd = Random.new(7)
	for _, r in { { 150, 198, 22, 7 }, { 330, 228, 26, 8 }, { 110, 224, 16, 5 } } do
		TL.ring(terr, r[1], r[2], r[3], r[4], TL.W.foam, 3)
		TL.ring(terr, r[1], r[2], r[3] * 0.55, r[4] * 0.55, TL.W.shallow, 2)
	end
	local fl = { rgba(228, 74, 74), rgba(248, 208, 80), rgba(246, 240, 214), rgba(150, 170, 255), rgba(246, 150, 190) }
	for i = 1, 240 do
		local x, y = rnd:NextInteger(0, W - 2), rnd:NextInteger(0, H - 2)
		if pond.dist(x, y) > 9 then
			local c = fl[rnd:NextInteger(1, #fl)]
			TL.put(terr, x, y, c); TL.put(terr, x + 1, y, c)
			if rnd:NextInteger(1, 3) == 1 then TL.put(terr, x, y - 1, c) end
		end
	end
	TL.image(stage, TL.present(terr), 1)

	local function inLogo(x, y) return x > 100 and x < 380 and y > 4 and y < 140 end
	local function free(x, y, m) return pond.dist(x, y) > (m or 10) and not inLogo(x, y) end
	for gy = 14, 262, 20 do
		for gx = -6, 490, 21 do
			local x, y = gx + rnd:NextInteger(-7, 7), gy + rnd:NextInteger(-6, 6)
			local edge = math.min(x, W - x)
			local want = edge < 118 or y < 40 or y > 244
			local keep = rnd:NextNumber() < (if edge < 60 then 0.82 else 0.5)
			local r = rnd:NextInteger(1, 10)
			if want and free(x, y, 14) and keep then
				TL.spr(stage, if r <= 4 then "tree0" elseif r <= 7 then "tree1" else "tree2", x, y)
			end
		end
	end
	local function scatter(name, n, ymin, ymax, extra)
		for i = 1, n do
			for try = 1, 12 do
				local x, y = rnd:NextInteger(8, W - 8), rnd:NextInteger(ymin, ymax)
				if free(x, y, 8) then TL.spr(stage, name, x, y, extra); break end
			end
		end
	end
	scatter("bush", 8, 60, 262); scatter("mushroom", 9, 130, 262); scatter("tallgrass", 14, 130, 262)
	scatter("flowers0", 6, 130, 262); scatter("flowers2", 5, 130, 262); scatter("stone1", 5, 140, 262)
	TL.spr(stage, "rabbit", 76, 166, { fw = 14, fi = 1 })
	TL.spr(stage, "log", 392, 168)

	for _, l in { { 152, 192, "lily0" }, { 300, 240, "lily1" }, { 372, 190, "lily2" }, { 118, 216, "lily1" }, { 212, 238, "lily2" }, { 410, 218, "lily0" } } do TL.spr(stage, l[3], l[1], l[2]) end
	TL.frog(stage, 154, 190, { z = 400 }); TL.frog(stage, 374, 188, { z = 400 })
	for _, k in { { "koi", 196, 192, 3, 1 }, { "koi", 228, 242, 6, 4 }, { "koi", 330, 202, 1, 6 }, { "koi", 138, 240, 5, 0 }, { "koi", 372, 234, 4, 3 },
		{ "koi", 96, 202, 0, 2 }, { "koi", 360, 180, 2, 5 }, { "moonkoi", 224, 214, 7, 2 }, { "moonkoi", 176, 226, 2, 7 }, { "koi", 424, 202, 3, 5 } } do
		TL.fish(stage, k[1], k[2], k[3], k[4], k[5])
	end
	TL.spr(stage, "dragonfly", 214, 160, { z = 900, fw = 11, fi = 0 }); TL.spr(stage, "butterfly", 64, 188, { z = 900, fw = 12, fi = 1 })
	TL.spr(stage, "butterfly", 420, 178, { z = 900, fw = 12, fi = 2 }); TL.spr(stage, "bird", 330, 154, { z = 900, fw = 16, fi = 0 })
	TL.image(stage, TL.present(TL.vignette(W, H, 0.5, { 8, 24, 20 })), 3000)

	-- logo
	local logo = TL.canvas(W, H)
	local x0, y0, cell, gap = 116, 22, 10, 16
	TL.titleShadow(logo, "POND", x0, y0, cell, gap, 3, 4, 7, rgba(8, 28, 36, 120), 3)
	local style = table.clone(TL.GOLD); style.bold = 3
	TL.title(logo, "POND", x0, y0, cell, gap, style)
	TL.ribbon(logo, 130, 104, 220, 26)
	TL.title(logo, "INCREMENTAL", 130 + (220 - TL.textWidth("INCREMENTAL", 2, 2)) // 2, 110, 2, 2, TL.CREAM)
	TL.image(stage, TL.present(logo), 5000)
	TL.spr(stage, "lily0", 150, 36, { scale = 2, z = 5100 })
	TL.frog(stage, 152, 32, { scale = 2, z = 5200 })
	TL.spr(stage, "sparkle", 368, 34, { scale = 2, z = 5100, fw = 7, fi = 0 })
	TL.spr(stage, "sparkle", 110, 92, { scale = 2, z = 5100, fw = 7, fi = 2 })
	TL.spr(stage, "sparkle", 354, 100, { scale = 1, z = 5100, fw = 7, fi = 1 })

	-- tap! ripples, cursor, floating number
	local ov = TL.canvas(W, H)
	local tx, ty = 258, 202
	TL.ring(ov, tx, ty + 3, 12, 4, rgba(255, 255, 255, 230))
	TL.ring(ov, tx, ty + 3, 22, 7, rgba(240, 250, 255, 190))
	TL.ring(ov, tx, ty + 3, 34, 11, rgba(240, 250, 255, 120), 3)
	local gold = table.clone(TL.GOLD); gold.outline = 2
	TL.titleShadow(ov, "+99K", 288, 156, 3, 3, 2, 2, 3, rgba(8, 28, 36, 120), 0)
	TL.title(ov, "+99K", 288, 156, 3, 3, gold)
	TL.image(stage, TL.present(ov), 5500)
	TL.cursor(stage, tx - 1, ty - 1, 2, 6000)
end
