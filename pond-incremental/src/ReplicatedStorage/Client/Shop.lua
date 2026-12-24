--!nocheck
-- The Pond Shop. Layout follows the reference shop (vault: Reference Screenshots), themed to the pond:
-- featured pass with scene + comparison, whole-pond bundle, today's deal, pass grid, food crates and pearl packs.
-- UI.lua hands over its helpers (H) each time the shop opens, so this file has no circular require.
local RS = game:GetService("ReplicatedStorage")
local Config = require(RS.Shared.Config)
local Rules = require(RS.Shared.Rules)
local Util = require(script.Parent.Util)
local Audio = require(script.Parent.Audio)

local Shop = {}
local H -- helpers from UI
local tab, featKey = "foryou", nil
local body -- the open shop body (nil or destroyed when closed)
local TOPH = 300 -- height of the featured / bundle / deal row

-- pass colour families: top, bottom, accent. gold = food, purple = automation, teal = away + world, blue = pearls
local FAM = {
	gold = { Color3.fromRGB(168, 108, 30), Color3.fromRGB(104, 62, 22), Color3.fromRGB(242, 184, 75) },
	purple = { Color3.fromRGB(104, 66, 160), Color3.fromRGB(62, 38, 104), Color3.fromRGB(204, 170, 255) },
	teal = { Color3.fromRGB(32, 118, 124), Color3.fromRGB(18, 70, 80), Color3.fromRGB(130, 236, 226) },
	blue = { Color3.fromRGB(52, 108, 178), Color3.fromRGB(30, 64, 118), Color3.fromRGB(160, 208, 255) },
}

-- ------------------------------------------------------------ small helpers
local function comma(n)
	local s = tostring(math.floor(n + 0.5))
	local out = s:reverse():gsub("(%d%d%d)", "%1,"):reverse()
	return (out:gsub("^,", ""))
end

local function owned(key) return H.St.passes ~= nil and H.St.passes[key] == true end

local function ownedCount()
	local n = 0
	for _, p in Config.PASSES do if owned(p.key) then n += 1 end end
	return n
end

local function saleTag(p)
	if not p.was or p.was <= p.price then return nil end
	local pct = math.floor((1 - p.price / p.was) * 100 + 0.5)
	return if pct == 50 then "HALF PRICE" else pct .. "% OFF"
end

local function product(key)
	for _, p in Config.PRODUCTS do if p.key == key then return p end end
	return nil
end

local function passSum()
	local n = 0
	for _, p in Config.PASSES do n += p.price end
	return n
end

local CENTER = Enum.TextXAlignment.Center

local function tagBox(parent, str, fill, txtCol, pos, w, h, ts)
	local t = H.box(parent, UDim2.fromOffset(w, h), pos, fill)
	H.text(t, str, UDim2.fromScale(1, 1), nil, ts or 13, txtCol, { TextXAlignment = CENTER, TextStrokeTransparency = 1 })
	return t
end

local function goldBtn(parent, str, size, pos, ts, onClick)
	local b = H.button(parent, str, size, pos, H.GOLD, ts)
	H.mk("Frame", { BackgroundColor3 = Color3.fromRGB(214, 140, 40), BorderSizePixel = 0, Size = UDim2.new(1, 0, 0, 4), Position = UDim2.new(0, 0, 1, -4), Active = false }, b)
	b.Activated:Connect(onClick)
	return b
end

local function ownedBox(parent, size, pos, str, ts)
	local o = H.box(parent, size, pos, H.PANEL_DD)
	H.mk("UIStroke", { Color = Color3.fromRGB(110, 200, 90), Thickness = 2, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, o)
	local hgt = size.Y.Offset
	if hgt >= 26 then H.ic(o, "check", 16, UDim2.fromOffset(10, (hgt - 16) // 2), "leaf") end
	H.text(o, str or "YOURS FOR EVER", UDim2.fromScale(1, 1), nil, ts or 16, H.GREENTXT, { TextXAlignment = CENTER })
	return o
end

local function startTimer(lbl)
	task.spawn(function()
		while lbl:IsDescendantOf(game) do
			local left = 86400 - os.time() % 86400
			lbl.Text = ("ENDS IN %02d:%02d:%02d"):format(left // 3600, left % 3600 // 60, left % 60)
			task.wait(1)
		end
	end)
end

local function featIndex()
	for i, p in Config.PASSES do if p.key == featKey then return i end end
	for i, p in Config.PASSES do if not owned(p.key) then return i end end
	return 1
end

-- ------------------------------------------------------------ the featured pass
local function scene(parent, p, size, pos)
	local fam = FAM[p.color]
	local f = H.mk("Frame", { Size = size, Position = pos, BackgroundColor3 = H.WHITE, BorderSizePixel = 0, ClipsDescendants = true }, parent)
	f.BackgroundColor3 = fam[2]:Lerp(H.INK, 0.35)
	H.mk("UIStroke", { Color = fam[3], Thickness = 2, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, f)
	for i, s in { { 0.13, 0.4, 14 }, { 0.85, 0.32, 12 }, { 0.8, 0.72, 16 }, { 0.2, 0.76, 12 } } do
		H.ic(f, "sparkle", s[3], UDim2.new(s[1], 0, s[2], 0), if i % 2 == 0 then "cream" else "gold")
	end
	local ban = H.mk("TextLabel", { BackgroundColor3 = H.INK, BackgroundTransparency = 0.25, Size = UDim2.new(1, -16, 0, 24), Position = UDim2.fromOffset(8, 8), Text = p.tagline,
		Font = H.FONT, TextScaled = true, TextColor3 = H.GOLD, BorderSizePixel = 0, Active = false }, f)
	H.mk("UITextSizeConstraint", { MaxTextSize = 16 }, ban)
	H.mk("UIPadding", { PaddingLeft = UDim.new(0, 6), PaddingRight = UDim.new(0, 6), PaddingTop = UDim.new(0, 3), PaddingBottom = UDim.new(0, 3) }, ban)
	local plate = H.mk("Frame", { Size = UDim2.fromOffset(72, 72), Position = UDim2.new(0.5, -36, 0.56, -36), BackgroundColor3 = fam[1], BorderSizePixel = 0, Active = false }, f)
	H.mk("UIStroke", { Color = H.GOLD, Thickness = 3, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, plate)
	H.ic(plate, p.icon, 48, UDim2.fromOffset(12, 12), "cream")
	tagBox(f, p.short, H.GOLD, H.INK, UDim2.new(0.5, -62, 1, -34), 124, 24, 16)
	return f
end

-- WITHOUT / WITH IT bars, or one line of text when a bar makes no sense
local function compare(parent, p, size, pos)
	local f = H.box(parent, size, pos, H.PANEL_DD)
	local rows
	if p.cmp == "rate" then
		local base = Rules.rate(H.St)
		if owned(p.key) then base /= 2 end
		base = math.max(base, 1)
		rows = { { "WITHOUT", Util.rate(base) .. "/s", 0.5 }, { "WITH IT", Util.rate(base * 2) .. "/s", 1 } }
	elseif p.cmp == "away" then rows = { { "WITHOUT", "3 h", 0.25 }, { "WITH IT", "12 h", 1 } }
	elseif p.cmp == "offline" then rows = { { "WITHOUT", "50%", 0.5 }, { "WITH IT", "100%", 1 } }
	elseif p.cmp == "pearls" then rows = { { "WITHOUT", "x1", 0.5 }, { "WITH IT", "x2", 1 } } end
	local w = size.X.Offset
	if rows then
		for i, r in rows do
			local y = 6 + (i - 1) * 26
			H.text(f, r[1], UDim2.fromOffset(62, 18), UDim2.fromOffset(8, y + 2), 12, H.TXT2)
			H.bar(f, UDim2.fromOffset(72, y + 3), UDim2.fromOffset(math.max(w - 72 - 76, 20), 14), r[3], if i == 1 then Color3.fromRGB(176, 140, 96) else H.MONEY)
			H.text(f, r[2], UDim2.fromOffset(66, 18), UDim2.new(1, -70, 0, y + 2), 13, if i == 1 then H.TXT else H.GREENTXT, { TextXAlignment = Enum.TextXAlignment.Right })
		end
	else
		H.text(f, p.how or "", UDim2.new(1, -16, 1, -8), UDim2.fromOffset(8, 4), 12, H.TXT, { TextWrapped = true, TextYAlignment = Enum.TextYAlignment.Center })
	end
	return f
end

-- arrows + one dot per pass
local function nav(parent, size, pos)
	local f = H.mk("Frame", { BackgroundTransparency = 1, Size = size, Position = pos }, parent)
	local n = #Config.PASSES
	local function step(d)
		local i = featIndex() + d
		if i < 1 then i = n elseif i > n then i = 1 end
		featKey = Config.PASSES[i].key
		Audio.play("click")
		Shop.render(true)
	end
	local l = H.button(f, "<", UDim2.fromOffset(34, 32), UDim2.fromOffset(0, 1), H.PANEL_D, 22)
	l.Activated:Connect(function() step(-1) end)
	local r = H.button(f, ">", UDim2.fromOffset(34, 32), UDim2.new(1, -34, 0, 1), H.PANEL_D, 22)
	r.Activated:Connect(function() step(1) end)
	local DOT, GAP, ACTIVE = 10, 6, 24
	local total = (n - 1) * (DOT + GAP) + ACTIVE
	local cur = featIndex()
	local x = math.floor((size.X.Offset - total) / 2)
	for i = 1, n do
		local isCur = i == cur
		local w = if isCur then ACTIVE else DOT
		local d = H.mk("Frame", { Size = UDim2.fromOffset(w, DOT), Position = UDim2.new(0, x, 0.5, -DOT // 2),
			BackgroundColor3 = if isCur then H.GOLD else Color3.fromRGB(108, 100, 92), BorderSizePixel = 0, Active = false }, f)
		H.mk("UIStroke", { Color = H.INK, Thickness = 2 }, d)
		x += w + GAP
	end
	return f
end

local function passBuy(parent, p, size, pos, ts)
	if owned(p.key) then
		local hgt = math.min(size.Y.Offset, 44)
		return ownedBox(parent, UDim2.new(size.X.Scale, size.X.Offset, 0, hgt), pos + UDim2.fromOffset(0, size.Y.Offset - hgt), "YOURS FOR EVER", math.min(ts, 18))
	end
	local b = H.moneyBtn(parent, "R$ " .. comma(p.price), size, pos, true, ts)
	b.Activated:Connect(function() Audio.play("click"); H.act("buyPass", p.key) end)
	return b
end

local function featured(parent, p, W)
	local card = H.box(parent, UDim2.fromOffset(W, TOPH), UDim2.new(), H.PANEL_DD, "Featured")
	H.mk("UIStroke", { Color = H.GOLD, Thickness = 3, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, card)
	local sceneW = math.floor(W * 0.46)
	scene(card, p, UDim2.fromOffset(sceneW, 168), UDim2.fromOffset(10, 10))
	compare(card, p, UDim2.fromOffset(sceneW, 62), UDim2.fromOffset(10, 186))
	nav(card, UDim2.fromOffset(sceneW, 34), UDim2.fromOffset(10, TOPH - 44))
	local x0 = 10 + sceneW + 14
	local rw = W - x0 - 12
	tagBox(card, "FOR EVER", H.GOLD, H.INK, UDim2.fromOffset(x0, 12), 88, 22, 13)
	local st = saleTag(p)
	if st and not owned(p.key) then tagBox(card, st, H.C.red, H.WHITE, UDim2.fromOffset(x0 + 96, 12), 108, 22, 13) end
	local t = H.text(card, p.name, UDim2.fromOffset(rw, 36), UDim2.fromOffset(x0, 40), 28, H.GOLD, { TextScaled = true })
	H.mk("UITextSizeConstraint", { MaxTextSize = 30 }, t)
	for i, line in p.perks do
		local y = 88 + (i - 1) * 26
		H.ic(card, "check", 18, UDim2.fromOffset(x0, y + 1), "leaf")
		H.text(card, line, UDim2.fromOffset(rw - 24, 20), UDim2.fromOffset(x0 + 24, y), 14, H.TXT, { TextTruncate = Enum.TextTruncate.AtEnd })
	end
	if st and not owned(p.key) then
		H.text(card, ("WAS <s>R$%s</s>, NOW <font color=\"#a0f578\">%s</font>"):format(comma(p.was), st), UDim2.fromOffset(rw, 18), UDim2.fromOffset(x0, TOPH - 10 - 56 - 22), 14, H.TXT2, { RichText = true })
	end
	passBuy(card, p, UDim2.fromOffset(rw, 56), UDim2.fromOffset(x0, TOPH - 10 - 56), 30)
	return card
end

-- ------------------------------------------------------------ right column: the whole-pond bundle and today's deal
local function bundleCard(parent, w, h)
	local B = Config.BUNDLE
	local tall = h > 230
	local card = H.mk("Frame", { Size = UDim2.fromOffset(w, h), BackgroundColor3 = H.WHITE, BorderSizePixel = 0 }, parent)
	H.mk("UIGradient", { Color = ColorSequence.new(Color3.fromRGB(132, 74, 188), Color3.fromRGB(62, 34, 112)), Rotation = 90 }, card)
	local ring = H.mk("UIStroke", { Color = H.WHITE, Thickness = 3, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, card)
	H.mk("UIGradient", { Rotation = 45, Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 120, 190)), ColorSequenceKeypoint.new(0.35, H.GOLD),
		ColorSequenceKeypoint.new(0.7, Color3.fromRGB(110, 230, 120)), ColorSequenceKeypoint.new(1, Color3.fromRGB(120, 170, 255)) }) }, ring)
	local tile = H.mk("Frame", { BackgroundColor3 = Color3.fromRGB(58, 30, 100), BorderSizePixel = 0, Size = UDim2.fromOffset(40, 40), Position = UDim2.fromOffset(8, 8), Active = false }, card)
	H.mk("UIStroke", { Color = H.GOLD, Thickness = 2 }, tile)
	H.ic(tile, B.icon, 28, UDim2.fromOffset(6, 6), "gold")
	H.text(card, string.upper(B.name), UDim2.fromOffset(w - 62, 40), UDim2.fromOffset(54, 8), 17, H.GOLD, { TextWrapped = true })
	H.text(card, ("All %d passes + all food +%d%%"):format(#Config.PASSES, math.floor(B.foodBonus * 100 + 0.5)), UDim2.fromOffset(w - 16, 18), UDim2.fromOffset(8, 54), 13, H.TXT)
	if tall then
		local x0 = math.floor((w - 178) / 2)
		for i, p in Config.PASSES do
			local col, row = (i - 1) % 4, (i - 1) // 4
			local mt = H.mk("Frame", { BackgroundColor3 = FAM[p.color][1], BorderSizePixel = 0, Size = UDim2.fromOffset(40, 40), Position = UDim2.fromOffset(x0 + col * 46, 88 + row * 46), Active = false }, card)
			H.mk("UIStroke", { Color = H.INK, Thickness = 2 }, mt)
			H.ic(mt, p.icon, 30, UDim2.fromOffset(5, 5), "cream")
		end
	else
		for i, p in Config.PASSES do
			local mt = H.mk("Frame", { BackgroundColor3 = FAM[p.color][1], BorderSizePixel = 0, Size = UDim2.fromOffset(24, 24), Position = UDim2.fromOffset(8 + (i - 1) * 27, 74), Active = false }, card)
			H.mk("UIStroke", { Color = H.INK, Thickness = 2 }, mt)
			H.ic(mt, p.icon, 18, UDim2.fromOffset(3, 3), "cream")
		end
	end
	local sum = passSum()
	H.text(card, ("SEPARATELY <s>R$%s</s>"):format(comma(sum)), UDim2.fromOffset(w - 16, 16), UDim2.fromOffset(8, if tall then h - 96 else 104), 13, H.TXT2, { RichText = true })
	if sum > B.price then tagBox(card, "SAVE R$" .. comma(sum - B.price), H.C.red, H.WHITE, UDim2.fromOffset(8, if tall then h - 74 else 122), 120, 18, 12) end
	local size, pos = UDim2.fromOffset(w - 16, 40), UDim2.fromOffset(8, h - 48)
	if owned(B.key) then ownedBox(card, size, pos, "YOURS FOR EVER", 18)
	else goldBtn(card, "BUY  R$ " .. comma(B.price), size, pos, 22, function() Audio.play("click"); H.act("buyPass", B.key) end) end
end

local function dealCard(parent, w, h, y, x)
	local D = product("deal")
	if not D then return end
	local N = product(D.normal)
	local card = H.box(parent, UDim2.fromOffset(w, h), UDim2.fromOffset(x or 0, y), H.PANEL_DD)
	H.mk("UIStroke", { Color = H.GOLD, Thickness = 2, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, card)
	H.text(card, "TODAY'S DEAL", UDim2.fromOffset(112, 18), UDim2.fromOffset(10, 6), 14, H.GOLD)
	local tl = H.text(card, "", UDim2.fromOffset(w - 118, 18), UDim2.fromOffset(108, 6), 12, H.TXT2, { TextXAlignment = Enum.TextXAlignment.Right })
	startTimer(tl)
	local tile = H.box(card, UDim2.fromOffset(40, 40), UDim2.fromOffset(10, 28), H.PANEL_D)
	H.ic(tile, D.icon, 28, UDim2.fromOffset(6, 6), "cream")
	H.text(card, D.name, UDim2.fromOffset(w - 62, 18), UDim2.fromOffset(56, 28), 15, H.TXT)
	if N then H.text(card, ("USUALLY R$%d  SAVE R$%d"):format(N.price, N.price - D.price), UDim2.fromOffset(w - 62, 14), UDim2.fromOffset(56, 48), 11, H.GREENTXT) end
	local sold = H.St.dealDay == math.floor(os.time() / 86400)
	local pos, size = UDim2.fromOffset(10, h - 32), UDim2.fromOffset(w - 20, 26)
	if sold then
		ownedBox(card, size, pos, "SOLD OUT - BACK TOMORROW", 12)
	else
		local b = H.moneyBtn(card, "R$ " .. comma(D.price), size, pos, true, 17)
		b.Activated:Connect(function() Audio.play("click"); H.act("buyProduct", D.key) end)
	end
	return card
end

-- full = bundle + deal stacked on the right (Passes tab). Otherwise the bundle gets the whole column (For You).
local function topSection(sc, CW, order, full)
	local top = H.mk("Frame", { BackgroundTransparency = 1, Size = UDim2.fromOffset(CW, TOPH), LayoutOrder = order }, sc)
	local rightW = 236
	local featW = math.max(CW - rightW - 10, 380)
	local p = Config.PASSES[featIndex()]
	featKey = p.key
	featured(top, p, featW)
	local col = H.mk("Frame", { BackgroundTransparency = 1, Size = UDim2.fromOffset(rightW, TOPH), Position = UDim2.fromOffset(featW + 10, 0) }, top)
	if full then
		bundleCard(col, rightW, 192)
		dealCard(col, rightW, TOPH - 200, 200)
	else
		bundleCard(col, rightW, TOPH)
	end
end

-- ------------------------------------------------------------ cards and grids
-- spec: icon, iconFill, name, sub, fam, tag, tagFill, tagText, price, gem (pearl price), on, owned (text), onBuy, onSelect, wide. big = roomier card.
local function offerCard(parent, w, spec, order, big)
	local fam = FAM[spec.fam or "gold"]
	local ch = if big then 128 else 100
	local f = H.mk("TextButton", { Text = "", AutoButtonColor = false, Size = UDim2.fromOffset(w, ch), BackgroundColor3 = H.WHITE, BorderSizePixel = 0, LayoutOrder = order or 0 }, parent)
	H.mk("UIGradient", { Color = ColorSequence.new(fam[1], fam[2]), Rotation = 90 }, f)
	H.mk("UIStroke", { Color = fam[3], Thickness = 2, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, f)
	local tileS, iconS = if big then 84 else 62, if big then 60 else 44
	local tile = H.mk("Frame", { BackgroundColor3 = fam[2]:Lerp(H.INK, 0.45), BorderSizePixel = 0, Size = UDim2.fromOffset(tileS, tileS), Position = UDim2.fromOffset(if big then 10 else 8, if big then 10 else 8), Active = false }, f)
	H.mk("UIStroke", { Color = H.INK, Thickness = 2 }, tile)
	H.ic(tile, spec.icon, iconS, UDim2.fromOffset((tileS - iconS) // 2, (tileS - iconS) // 2), spec.iconFill or "cream")
	local tx = tileS + (if big then 24 else 16)
	local bh = if big then 36 else 30
	local bw, bx, by = w - tx - 8, tx, ch - 8 - bh
	if spec.wide then bw = math.min(w - 300, 240); bx = w - bw - 12; by = 34 end
	local tagW = if spec.tag then #spec.tag * 6 + 12 else 0
	local nm = H.text(f, spec.name, UDim2.fromOffset(w - tx - 8, 22), UDim2.fromOffset(tx, if big then 14 else 8), if big then 20 else 17, H.TXT, { TextScaled = true })
	H.mk("UITextSizeConstraint", { MaxTextSize = if big then 20 else 17, MinTextSize = 10 }, nm)
	H.text(f, spec.sub, UDim2.fromOffset(if spec.wide then w - tx - bw - 24 else w - tx - 8, if big then 40 else 28), UDim2.fromOffset(tx, if big then 40 else 27), if big then 13 else 11, H.TXT2,
		{ TextWrapped = true, TextYAlignment = Enum.TextYAlignment.Top })
	if spec.tag then tagBox(f, spec.tag, spec.tagFill or H.C.red, spec.tagText or H.WHITE, UDim2.new(1, -tagW - 6, 0, -7), tagW, 16, 10) end
	if spec.owned then
		ownedBox(f, UDim2.fromOffset(bw, bh), UDim2.fromOffset(bx, by), spec.owned, 14)
	else
		local mb = H.moneyBtn(f, spec.price, UDim2.fromOffset(bw, bh), UDim2.fromOffset(bx, by), spec.on ~= false, if big then 19 else 17)
		if spec.gem then
			H.ic(mb, "gem", 20, UDim2.fromOffset(8, (bh - 20) // 2), "blue")
			mb.TextXAlignment = Enum.TextXAlignment.Right
			H.mk("UIPadding", { PaddingRight = UDim.new(0, 12) }, mb)
		end
		mb.Activated:Connect(spec.onBuy)
	end
	if spec.onSelect then f.Activated:Connect(spec.onSelect) end
	return f
end

local function grid(parent, CW, order, big)
	local cols = if CW < 560 then 2 else 3
	local cellW = math.floor((CW - (cols - 1) * 8) / cols)
	local g = H.mk("Frame", { BackgroundTransparency = 1, Size = UDim2.fromOffset(CW, 0), AutomaticSize = Enum.AutomaticSize.Y, LayoutOrder = order }, parent)
	H.mk("UIGridLayout", { CellSize = UDim2.fromOffset(cellW, if big then 128 else 100), CellPadding = UDim2.fromOffset(8, if big then 12 else 8), SortOrder = Enum.SortOrder.LayoutOrder }, g)
	return g, cellW
end

local function header(parent, CW, order, title, sub)
	local f = H.mk("Frame", { BackgroundTransparency = 1, Size = UDim2.fromOffset(CW, 30), LayoutOrder = order }, parent)
	local row = H.mk("Frame", { BackgroundTransparency = 1, Size = UDim2.fromOffset(CW, 26) }, f)
	H.mk("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 10), VerticalAlignment = Enum.VerticalAlignment.Center, SortOrder = Enum.SortOrder.LayoutOrder }, row)
	H.text(row, title, UDim2.fromOffset(0, 24), nil, 20, H.GOLD, { AutomaticSize = Enum.AutomaticSize.X, LayoutOrder = 1 })
	if sub then H.text(row, sub, UDim2.fromOffset(0, 24), nil, 13, H.TXT2, { AutomaticSize = Enum.AutomaticSize.X, LayoutOrder = 2 }) end
	H.mk("Frame", { BackgroundColor3 = H.GOLD, BackgroundTransparency = 0.55, BorderSizePixel = 0, Size = UDim2.fromOffset(CW, 2), Position = UDim2.fromOffset(0, 27), Active = false }, f)
end

local function banner(parent, CW, order, icon, title, text)
	local f = H.box(parent, UDim2.fromOffset(CW, 64), UDim2.new(), H.PANEL_DD)
	f.LayoutOrder = order
	local tile = H.box(f, UDim2.fromOffset(42, 42), UDim2.fromOffset(12, 11), H.PANEL_D)
	H.ic(tile, icon, 30, UDim2.fromOffset(6, 6), "gold")
	H.text(f, title, UDim2.fromOffset(CW - 80, 18), UDim2.fromOffset(66, 8), 15, H.GOLD)
	H.text(f, text, UDim2.fromOffset(CW - 80, 32), UDim2.fromOffset(66, 28), 13, H.TXT, { TextWrapped = true, TextYAlignment = Enum.TextYAlignment.Top })
	return f
end

local function passSpec(p)
	local has = owned(p.key)
	return { icon = p.icon, name = p.name, sub = p.sub, fam = p.color, tag = if has then nil else saleTag(p), price = "R$ " .. comma(p.price), owned = if has then "YOURS FOR EVER" else nil,
		onBuy = function() Audio.play("click"); H.act("buyPass", p.key) end,
		onSelect = function() featKey = p.key; Audio.play("click"); Shop.render(true) end }
end

local function crateSpec(p)
	return { icon = p.icon, name = p.name, sub = p.sub, fam = "gold", price = "R$ " .. comma(p.price),
		onBuy = function() Audio.play("click"); H.act("buyProduct", p.key) end }
end

local function packSpec(p, base)
	local bonus = math.floor((p.pearls / p.price) / base * 100 + 0.5) - 100
	return { icon = "gem", iconFill = "white", name = p.name, fam = "blue", price = "R$ " .. comma(p.price),
		sub = ("%s pearls%s"):format(comma(p.pearls), if bonus > 0 then ("  +%d%% bonus"):format(bonus) else ""),
		tag = if p.best then "BEST VALUE" else nil, tagFill = H.GOLD, tagText = H.INK,
		onBuy = function() Audio.play("click"); H.act("buyProduct", p.key) end }
end

local function pearlSpec(it)
	return { icon = it.icon, name = it.name, sub = it.blurb, fam = "teal", gem = true, price = tostring(it.cost), on = H.St.pearls >= it.cost,
		onBuy = function()
			if H.St.pearls >= it.cost then
				H.act("shopBuy", it.id); Audio.play("buy")
				task.delay(0.4, function() if Shop.shown() then Shop.render(true) end end)
			else
				Audio.play("alert"); H.toast("Not enough pearls. Pearl packs are in the Pearls tab.", true)
			end
		end }
end

local function packList()
	local packs = {}
	for _, p in Config.PRODUCTS do if p.kind == "pearls" then table.insert(packs, p) end end
	local base = if packs[1] then packs[1].pearls / packs[1].price else 1
	return packs, base
end

-- ------------------------------------------------------------ the shop window
function Shop.render(silent)
	local aw, ah = H.avail()
	local W, Hh = math.clamp(aw - 16, 560, 1020), math.clamp(ah - 16, 340, 612)
	local b = H.openModal("POND SHOP", W, Hh, { silent = silent })
	body = b
	local bodyW, bodyH = W - 24, Hh - 60
	local head = b.Parent:FindFirstChild("Head")
	if head then
		local title = head:FindFirstChild("Title")
		if title then title.TextXAlignment = CENTER; title.Position = UDim2.new(); title.Size = UDim2.new(1, 0, 1, -4); title.TextSize = 28 end
		local gi = H.ic(head, "gift", 30, UDim2.new(0.5, -118, 0, 6), "gold")
		if gi then gi.ZIndex = 53 end
	end

	-- sidebar
	local side = H.mk("Frame", { BackgroundTransparency = 1, Size = UDim2.new(0, 168, 1, 0) }, b)
	local tabs = { { "foryou", "For You", "star" }, { "passes", "Passes", "gift" }, { "boosts", "Boosts", "bolt" }, { "pearls", "Pearls", "gem" } }
	for i, t in tabs do
		local on = t[1] == tab
		local btn = H.button(side, t[2], UDim2.new(1, 0, 0, 50), UDim2.fromOffset(0, (i - 1) * 58), if on then H.GOLD else H.PANEL_D, 20)
		btn.TextXAlignment = Enum.TextXAlignment.Left
		H.mk("UIPadding", { PaddingLeft = UDim.new(0, 50) }, btn)
		H.ic(btn, t[3], 30, UDim2.fromOffset(-42, 9), if on then "wood" elseif t[1] == "pearls" then "blue" else "gold")
		btn.Activated:Connect(function() Audio.play("click"); tab = t[1]; Shop.render(true) end)
	end
	local sale
	for _, p in Config.PASSES do if saleTag(p) and not owned(p.key) then sale = saleTag(p) end end
	if sale then tagBox(side, sale, H.C.red, H.WHITE, UDim2.new(1, -104, 0, 49), 104, 18, 12) end
	local pearls = H.box(side, UDim2.new(1, 0, 0, 62), UDim2.fromOffset(0, 4 * 58 + 4), H.PANEL_DD)
	H.text(pearls, "YOUR PEARLS", UDim2.new(1, 0, 0, 16), UDim2.fromOffset(10, 5), 12, H.TXT2)
	H.ic(pearls, "gem", 28, UDim2.fromOffset(10, 26), "blue")
	H.text(pearls, tostring(H.St.pearls), UDim2.new(1, -50, 0, 28), UDim2.fromOffset(46, 26), 22, H.TXT)
	local pb = H.box(side, UDim2.new(1, 0, 0, 84), UDim2.new(0, 0, 1, -84), H.PANEL_DD)
	H.text(pb, "PASSES", UDim2.fromOffset(80, 18), UDim2.fromOffset(10, 6), 14, H.GOLD)
	H.text(pb, ownedCount() .. " / " .. #Config.PASSES, UDim2.fromOffset(70, 22), UDim2.new(1, -78, 0, 4), 18, H.TXT, { TextXAlignment = Enum.TextXAlignment.Right })
	H.bar(pb, UDim2.fromOffset(10, 34), UDim2.new(1, -20, 0, 10), ownedCount() / #Config.PASSES, H.MONEY)
	H.text(pb, "Yours for ever.", UDim2.new(1, -20, 0, 18), UDim2.fromOffset(10, 52), 13, H.TXT2)

	-- content
	local CW = bodyW - 180 - 12
	local sc = H.mk("ScrollingFrame", { BackgroundTransparency = 1, Size = UDim2.new(1, -180, 1, 0), Position = UDim2.fromOffset(180, 0), CanvasSize = UDim2.new(),
		AutomaticCanvasSize = Enum.AutomaticSize.Y, ScrollBarThickness = 6, BorderSizePixel = 0, ScrollBarImageColor3 = H.GOLD }, b)
	H.mk("UIListLayout", { Padding = UDim.new(0, 10), SortOrder = Enum.SortOrder.LayoutOrder }, sc)
	local n = 0
	local function nx() n += 1; return n end
	if tab == "foryou" then
		topSection(sc, CW, nx(), false)
		-- deal next to the starter pack (or a crate once the starter pack is used)
		local half = math.floor((CW - 10) / 2)
		local row = H.mk("Frame", { BackgroundTransparency = 1, Size = UDim2.fromOffset(CW, 100), LayoutOrder = nx() }, sc)
		dealCard(row, half, 100, 0, 0)
		local sp = product("starter")
		local spec
		if sp and not H.St.starter then
			spec = { icon = sp.icon, name = sp.name, sub = sp.sub, fam = "gold", tag = "BEST FIRST BUY", tagFill = H.GOLD, tagText = H.INK, price = "R$ " .. comma(sp.price),
				onBuy = function() Audio.play("click"); H.act("buyProduct", sp.key) end }
		else
			spec = crateSpec(product("food3"))
		end
		offerCard(row, half, spec, 1).Position = UDim2.fromOffset(half + 10, 0)
		header(sc, CW, nx(), "POPULAR", "what players buy most")
		local g, cw = grid(sc, CW, nx())
		local packs, base = packList()
		for _, p in packs do if p.best then offerCard(g, cw, packSpec(p, base), 1) end end
		offerCard(g, cw, crateSpec(product("food12")), 2)
		if Config.SHOP[4] then offerCard(g, cw, pearlSpec(Config.SHOP[4]), 3) end
	elseif tab == "passes" then
		topSection(sc, CW, nx(), true)
		header(sc, CW, nx(), "PASSES", "yours for ever")
		local g, cw = grid(sc, CW, nx())
		for i, p in Config.PASSES do offerCard(g, cw, passSpec(p), i) end
	elseif tab == "boosts" then
		banner(sc, CW, nx(), "bread", "FOOD GROWS WITH YOUR POND", "Crates are worth hours of what your pond makes right now, so the bigger your pond, the more each one gives.")
		header(sc, CW, nx(), "FOOD CRATES", "instant food, paid in Robux")
		local g, cw = grid(sc, CW, nx(), true)
		local k = 0
		for _, p in Config.PRODUCTS do
			if p.kind == "food" then k += 1; offerCard(g, cw, crateSpec(p), k, true) end
		end
		header(sc, CW, nx(), "PEARL BOOSTS", "paid with pearls")
		local g2, cw2 = grid(sc, CW, nx(), true)
		for i, it in Config.SHOP do offerCard(g2, cw2, pearlSpec(it), i, true) end
	else
		banner(sc, CW, nx(), "gem", "PEARLS NEVER EXPIRE", "Spend them on boosts any time. You also earn them free from goals, daily gifts and chasing off fishermen.")
		header(sc, CW, nx(), "PEARL PACKS", "bigger packs give more pearls per R$")
		local g, cw = grid(sc, CW, nx(), true)
		local packs, base = packList()
		for i, p in packs do offerCard(g, cw, packSpec(p, base), i, true) end
		header(sc, CW, nx(), "WHAT PEARLS BUY", "spend them in Boosts")
		local g2, cw2 = grid(sc, CW, nx(), true)
		local k = 0
		for _, it in Config.SHOP do k += 1; offerCard(g2, cw2, pearlSpec(it), k, true) end
	end
	H.mk("Frame", { BackgroundTransparency = 1, Size = UDim2.fromOffset(CW, 4), LayoutOrder = nx() }, sc)
	H.zfix(b)
end

function Shop.open(t, h)
	H = h
	if t then tab = t end
	featKey = nil
	Shop.render(false)
end

function Shop.refresh() Shop.render(true) end

function Shop.shown() return body ~= nil and body:IsDescendantOf(game) end

return Shop