--!nocheck
-- Thumbnail 3: NIGHT / SHOO THE FISHERMEN. Moonlit pond, lantern glow, fireflies, glowing moonkoi, anglers with alert bubbles, a cursor shooing them.
local TL = require(script.Parent.Engine)
local rgba, P = TL.rgba, TL.P
local TINT = Color3.fromRGB(140, 160, 232)
local KOI_TINT = Color3.fromRGB(196, 206, 255)

return function()
	local W, H = 480, 270
	local stage = TL.stage(W, H)
	local rnd = Random.new(99)

	local terr = TL.canvas(W, H)
	TL.grass(terr, 61)
	local pond = TL.blob(318, 196, 196, 66, 9, 0.08)
	local NW = { deep = rgba(14, 32, 92), mid = rgba(22, 52, 124), light = rgba(36, 80, 158), shallow = rgba(66, 118, 190), foam = rgba(196, 218, 244),
		wet = rgba(58, 42, 40), sand = rgba(118, 108, 92), sandD = rgba(94, 84, 70) }
	TL.water(terr, pond, 71, NW)
	TL.shade(terr, function(x, y) return rgba(10, 18, 66, if pond.dist(x, y) > 5 then 150 else 36) end)
	TL.ellipse(terr, 384, 196, 13, 44, rgba(190, 220, 255, 46))
	TL.ellipse(terr, 384, 196, 7, 28, rgba(220, 238, 255, 60))
	for i = 1, 22 do
		local y = rnd:NextInteger(158, 236)
		local half = math.floor(12 * (1 - math.abs(y - 196) / 46))
		local w = rnd:NextInteger(3, math.max(4, half))
		local x = 384 + rnd:NextInteger(-half, half)
		TL.rect(terr, x, y, w, 1, rgba(230, 244, 255, 170))
	end
	local moonkoi = { { 232, 198, 7, 2 }, { 320, 234, 2, 7 }, { 404, 164, 3, 4 } }
	for _, m in moonkoi do TL.glow(terr, m[1], m[2], 26, rgba(150, 200, 255), 0.55) end
	for _, r in { { 190, 214, 22, 6 }, { 270, 160, 18, 5 }, { 430, 232, 24, 7 } } do
		TL.ring(terr, r[1], r[2], r[3], r[4], rgba(190, 214, 244, 200), 3); TL.ring(terr, r[1], r[2], r[3] * 0.55, r[4] * 0.55, rgba(150, 190, 235, 200), 2)
	end
	TL.image(stage, TL.present(terr), 1)

	local function S(name, x, y, o) o = o or {}; o.tint = o.tint or TINT; return TL.spr(stage, name, x, y, o) end
	local function free(x, y, m)
		if pond.dist(x, y) < (m or 12) then return false end
		if x > 40 and x < 310 and y < 130 then return false end
		if x > 40 and x < 220 and y > 128 and y < 250 then return false end
		return true
	end
	for gy = 12, 262, 19 do
		for gx = -6, 490, 20 do
			local x, y = gx + rnd:NextInteger(-6, 6), gy + rnd:NextInteger(-5, 5)
			local edge = math.min(x, W - x)
			local r = rnd:NextInteger(1, 10)
			local keep = rnd:NextNumber() < (if edge < 50 then 0.85 else 0.45)
			if free(x, y, 16) and (edge < 100 or y < 40 or y > 246) and keep then
				S(if r <= 4 then "tree0" elseif r <= 7 then "tree1" else "tree2", x, y)
			end
		end
	end
	for i = 1, 22 do
		for try = 1, 10 do
			local x, y = rnd:NextInteger(6, W - 6), rnd:NextInteger(120, 264)
			if free(x, y, 8) then S(({ "bush", "mushroom", "tallgrass", "flowers0", "flowers2", "stone1" })[rnd:NextInteger(1, 6)], x, y); break end
		end
	end
	for _, l in { { 170, 176, "lily0" }, { 268, 246, "lily1" }, { 446, 150, "lily2" }, { 372, 190, "lily1" }, { 232, 150, "lily2" } } do S(l[3], l[1], l[2]) end
	for _, k in { { 190, 190, 3, 1 }, { 250, 226, 6, 4 }, { 318, 162, 1, 6 }, { 430, 196, 4, 3 }, { 200, 238, 0, 2 }, { 290, 200, 2, 5 }, { 470, 170, 5, 0 } } do
		TL.fish(stage, "koi", k[1], k[2], k[3], k[4], { tint = KOI_TINT })
	end
	for _, m in moonkoi do TL.fish(stage, "moonkoi", m[1], m[2], m[3], m[4]) end

	local lanterns = { { 110, 218 }, { 236, 134 }, { 430, 136 }, { 178, 258 }, { 70, 128 } }
	for _, l in lanterns do TL.spr(stage, "lantern", l[1], l[2], { tint = Color3.fromRGB(255, 240, 220) }) end

	local mt = Color3.fromRGB(190, 200, 255)
	TL.man(stage, "angler", 100, 204, 3, { tint = mt, scale = 2 })
	TL.man(stage, "boy", 138, 248, 5, { tint = mt, scale = 2 })
	TL.man(stage, "netter", 304, 130, 6, { tint = mt, scale = 2 })
	TL.man(stage, "crew", 38, 222, 2, { tint = mt, scale = 2 })
	TL.spr(stage, "alert", 100, 154, { scale = 2, z = 3000 })
	TL.spr(stage, "alert", 304, 80, { scale = 2, z = 3000 })
	TL.spr(stage, "alert", 38, 172, { scale = 2, z = 3000 })
	TL.spr(stage, "alert", 138, 196, { scale = 2, z = 3000 })

	local gl = TL.canvas(W, H)
	for _, l in lanterns do
		TL.glow(gl, l[1], l[2] - 22, 34, rgba(255, 186, 90), 0.95)
		TL.ellipse(gl, l[1], l[2] + 1, 22, 7, rgba(255, 200, 120, 38))
	end
	for i = 1, 40 do
		local x, y = rnd:NextInteger(6, W - 6), rnd:NextInteger(8, H - 8)
		TL.glow(gl, x, y, 6, rgba(220, 255, 120), 0.9)
		TL.put(gl, x, y, rgba(255, 255, 190)); TL.put(gl, x + 1, y, rgba(255, 255, 190))
	end
	local sx, sy, ex, ey = 118, 176, 160, 210
	for t = 0, 60 do
		local u = t / 60
		TL.put(gl, math.floor(sx + (ex - sx) * u), math.floor(sy + (ey - sy) * u + math.sin(u * math.pi) * 6), rgba(240, 244, 236, 230))
	end
	TL.rect(gl, ex - 1, ey - 1, 3, 3, rgba(236, 70, 60)); TL.put(gl, ex, ey - 2, rgba(255, 255, 255))
	TL.ring(gl, ex, ey + 2, 8, 3, rgba(220, 238, 255, 210)); TL.ring(gl, ex, ey + 2, 14, 5, rgba(200, 224, 250, 130), 3)
	TL.image(stage, TL.present(gl), 3200)
	TL.image(stage, TL.present(TL.vignette(W, H, 0.62, { 4, 8, 34 })), 3300)

	local ov = TL.canvas(W, H)
	local big = table.clone(TL.GOLD); big.bold = 3
	TL.titleShadow(ov, "SHOO!", 22, 16, 9, 12, 3, 4, 7, rgba(4, 10, 36, 150), 3)
	TL.title(ov, "SHOO!", 22, 16, 9, 12, big)
	TL.ribbon(ov, 34, 94, 232, 24)
	TL.title(ov, "PROTECT YOUR POND", 34 + (232 - TL.textWidth("PROTECT YOUR POND", 2, 2)) // 2, 100, 2, 2, TL.CREAM)
	local gold = table.clone(TL.GOLD); gold.outline = 2
	TL.titleShadow(ov, "+60", 150, 128, 3, 3, 2, 2, 3, rgba(4, 10, 36, 150), 0)
	TL.title(ov, "+60", 150, 128, 3, 3, gold)
	local small = table.clone(TL.GOLD); small.bold = 1; small.outline = 2
	TL.titleShadow(ov, "POND", 352, 212, 4, 8, 2, 2, 3, rgba(4, 10, 36, 150), 1)
	TL.title(ov, "POND", 352, 212, 4, 8, small)
	TL.ribbon(ov, 348, 246, 112, 16)
	TL.title(ov, "INCREMENTAL", 348 + (112 - TL.textWidth("INCREMENTAL", 1, 1)) // 2, 251, 1, 1, TL.CREAM)
	TL.image(stage, TL.present(ov), 5000)
	TL.cursor(stage, 120, 168, 2, 6000)
	TL.spr(stage, "sparkle", 134, 164, { scale = 2, z = 5100, fw = 7, fi = 2 })
	TL.spr(stage, "sparkle", 82, 168, { scale = 2, z = 5100, fw = 7, fi = 0 })
end
