--!nocheck
-- ICON (512x512 = 128x128 canvas at 4x): a chunky gold "P" on the pond, koi circling, lily pad + frog emblem, tap ripples.
local TL = require(script.Parent.Engine)
local rgba = TL.rgba

return function()
	local W, H = 128, 128
	local stage = TL.stage(W, H)
	local rnd = Random.new(4)

	local terr = TL.canvas(W, H)
	TL.grass(terr, 83)
	local pond = TL.blob(64, 68, 64, 54, 15, 0.07)
	TL.water(terr, pond, 91)
	for _, r in { { 64, 70, 54, 44 }, { 64, 70, 40, 32 } } do TL.ring(terr, r[1], r[2], r[3], r[4], TL.W.foam, 3) end
	local fl = { rgba(228, 74, 74), rgba(248, 208, 80), rgba(246, 240, 214), rgba(150, 170, 255) }
	for i = 1, 60 do
		local x, y = rnd:NextInteger(0, W - 2), rnd:NextInteger(0, H - 2)
		if pond.dist(x, y) > 8 then local c = fl[rnd:NextInteger(1, #fl)]; TL.put(terr, x, y, c); TL.put(terr, x + 1, y, c) end
	end
	TL.image(stage, TL.present(terr), 1)

	-- corner trees frame it, koi circle the letter
	for _, t in { { 12, 34, "tree0" }, { 112, 30, "tree2" }, { 8, 130, "tree1" }, { 120, 132, "tree0" }, { 40, 12, "tree1" }, { 92, 8, "tree0" } } do TL.spr(stage, t[3], t[1], t[2]) end
	TL.spr(stage, "bush", 18, 112); TL.spr(stage, "mushroom", 108, 108); TL.spr(stage, "tallgrass", 6, 96)
	TL.spr(stage, "lily1", 96, 118); TL.spr(stage, "lily2", 22, 104)
	TL.fish(stage, "koi", 15, 72, 4, 2, { z = 200 })
	TL.fish(stage, "koi", 113, 56, 0, 5, { z = 200 })
	TL.fish(stage, "moonkoi", 104, 98, 6, 3, { z = 200 })

	-- the P
	local lg = TL.canvas(W, H)
	local cell, x0, y0 = 12, 34, 20
	local style = table.clone(TL.GOLD); style.bold = 2; style.outline = 3
	TL.titleShadow(lg, "P", x0, y0, cell, 0, 3, 3, 5, rgba(8, 28, 36, 130), 2)
	TL.title(lg, "P", x0, y0, cell, 0, style)
	TL.image(stage, TL.present(lg), 3000)
	TL.spr(stage, "lily0", 52, 27, { scale = 1, z = 3100 })
	TL.frog(stage, 53, 25, { scale = 1, z = 3200 })
	TL.spr(stage, "sparkle", 98, 34, { scale = 1, z = 3100, fw = 7, fi = 0 })
	TL.spr(stage, "sparkle", 22, 54, { scale = 1, z = 3100, fw = 7, fi = 2 })
end
