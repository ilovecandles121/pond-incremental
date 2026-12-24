--!nocheck
-- HUD and panels, themed to the pond: leafy greens, warm wood, cream text, bright green for anything you spend.
local RS = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")
local Config = require(RS.Shared.Config)
local Rules = require(RS.Shared.Rules)
local Art = require(script.Parent.Art)
local World = require(script.Parent.World)
local Audio = require(script.Parent.Audio)
local Util = require(script.Parent.Util)
local Controller = require(script.Parent.Controller)
local C, FONT = Util.C, Util.FONT
local fmt = Util.fmt

local MONEY, MONEY_D, MONEY_OFF, MONEY_OFF_D = Color3.fromRGB(70, 218, 60), Color3.fromRGB(26, 124, 34), Color3.fromRGB(92, 118, 80), Color3.fromRGB(56, 76, 50)
local WHITE, INK, GOLD = Color3.new(1, 1, 1), C.ink, C.gold
local PANEL, PANEL_D, PANEL_DD = Color3.fromRGB(112, 74, 46), Color3.fromRGB(72, 46, 30), Color3.fromRGB(46, 29, 20)
local HEAD, HEAD_D = Color3.fromRGB(74, 168, 64), Color3.fromRGB(40, 110, 44)
local TXT, TXT2 = Color3.fromRGB(255, 244, 214), Color3.fromRGB(238, 218, 170)
local GREENTXT = Color3.fromRGB(160, 245, 120)
local curCat, headers, tabBtns = "Pond", {}, {}

local UI = {}
local St, act, gui, root, uiScale
local cards, dockBtns = {}, {}
local panel, panelOpen, panelTog, toastBox, modal, shopTag, evLabel
local statCrumbs, statRate, statPearls, statRoom, statDay, statPond, pondFill
local goalText, goalBar, goalFill, goalBtn
local touchOnly = game:GetService("UserInputService").TouchEnabled and not game:GetService("UserInputService").MouseEnabled

local function mk(class, props, parent)
	local o = Instance.new(class)
	for k, v in props do o[k] = v end
	if class == "UIStroke" and props.ApplyStrokeMode == nil and parent and (parent:IsA("TextButton") or parent:IsA("TextLabel")) then o.ApplyStrokeMode = Enum.ApplyStrokeMode.Border end
	o.Parent = parent
	return o
end

local function box(parent, size, pos, color, name)
	local f = mk("Frame", { Name = name or "Box", Size = size, Position = pos or UDim2.new(), BackgroundColor3 = color or PANEL, BorderSizePixel = 0, Active = true }, parent)
	mk("UIStroke", { Color = INK, Thickness = 2, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, f)
	return f
end

local function text(parent, str, size, pos, ts, col, props)
	local t = mk("TextLabel", { BackgroundTransparency = 1, Text = str, Size = size, Position = pos or UDim2.new(), Font = FONT, TextSize = ts or 16,
		TextColor3 = col or TXT, TextXAlignment = Enum.TextXAlignment.Left, Active = false, TextStrokeColor3 = INK, TextStrokeTransparency = 0.55 }, parent)
	if props then for k, v in props do t[k] = v end end
	return t
end

local PIXELCOL = { cream = Art.P.cream, gold = Art.P.gold, white = Art.P.white, blue = Art.P.blue, red = Art.P.red, leaf = Art.P.g4, wood = Art.P.wood }
local function ic(parent, name, px, pos, fillName)
	local s = Art.icon(name, PIXELCOL[fillName or "cream"], Art.P.ink)
	if not s then return nil end
	return mk("ImageLabel", { BackgroundTransparency = 1, ImageContent = Content.fromObject(s.img), ResampleMode = Enum.ResamplerMode.Pixelated,
		Size = UDim2.fromOffset(px, px), Position = pos or UDim2.new(), Active = false }, parent)
end

local function lum(c) return 0.299 * c.R + 0.587 * c.G + 0.114 * c.B end

-- a plain button; dark ink text on light fills, cream text on dark fills
local function button(parent, str, size, pos, col, ts)
	local light = lum(col or TXT) > 0.5
	local b = mk("TextButton", { Text = str, Size = size, Position = pos, BackgroundColor3 = col or TXT, TextColor3 = if light then INK else TXT, Font = FONT, TextSize = ts or 18,
		BorderSizePixel = 0, AutoButtonColor = true }, parent)
	mk("UIStroke", { Color = INK, Thickness = 2 }, b)
	return b
end

-- the bright green "this costs money" button, like a store buy button
local function moneyBtn(parent, label, size, pos, on, ts)
	local b = mk("TextButton", { Text = label, Size = size, Position = pos, BackgroundColor3 = if on then MONEY else MONEY_OFF, TextColor3 = WHITE, Font = FONT, TextSize = ts or 18,
		BorderSizePixel = 0, AutoButtonColor = true, TextStrokeColor3 = if on then MONEY_D else MONEY_OFF_D, TextStrokeTransparency = 0 }, parent)
	mk("UIStroke", { Color = INK, Thickness = 2 }, b)
	mk("Frame", { BackgroundColor3 = if on then MONEY_D else MONEY_OFF_D, BorderSizePixel = 0, Size = UDim2.new(1, 0, 0, 4), Position = UDim2.new(0, 0, 1, -4), Active = false }, b)
	return b
end

local function passById(key) for _, p in Config.PASSES do if p.key == key then return p end end end

-- ------------------------------------------------------------ toast
function UI.toast(msg, bad)
	if not toastBox then return end
	local t = mk("TextLabel", { BackgroundColor3 = PANEL_DD, BackgroundTransparency = 0.1, Size = UDim2.fromOffset(0, 28), AutomaticSize = Enum.AutomaticSize.X, Font = FONT, TextSize = 16,
		Text = "  " .. msg .. "  ", TextColor3 = if bad then Color3.fromRGB(255, 196, 176) else TXT, BorderSizePixel = 0, Active = false }, toastBox)
	mk("UIStroke", { Color = if bad then C.red else HEAD, Thickness = 2 }, t)
	if #toastBox:GetChildren() > 6 then toastBox:FindFirstChildOfClass("TextLabel"):Destroy() end
	task.delay(3.6, function()
		if t.Parent then
			local tw = TweenService:Create(t, TweenInfo.new(0.4), { BackgroundTransparency = 1, TextTransparency = 1 })
			tw:Play(); tw.Completed:Wait(); t:Destroy()
		end
	end)
end

-- ------------------------------------------------------------ modal
local function closeModal()
	if modal then modal:Destroy(); modal = nil end
end

local function openModal(title, w, h, opts)
	closeModal()
	if not (opts and opts.silent) then Audio.play("open") end
	modal = mk("TextButton", { Text = "", BackgroundColor3 = Color3.new(0, 0, 0), BackgroundTransparency = 0.5, Size = UDim2.fromScale(1, 1), AutoButtonColor = false, ZIndex = 50, BorderSizePixel = 0 }, root)
	local p = box(modal, UDim2.fromOffset(w, h), UDim2.fromScale(0.5, 0.5), PANEL, "Panel")
	p.AnchorPoint = Vector2.new(0.5, 0.5)
	local aw, ah = root.AbsoluteSize.X / uiScale.Scale, root.AbsoluteSize.Y / uiScale.Scale
	mk("UIScale", { Scale = math.clamp(math.min((aw - 16) / w, (ah - 16) / h), 0.5, 1) }, p)
	p.ZIndex = 51
	mk("UIStroke", { Color = GOLD, Thickness = 3, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, p)
	local head = mk("Frame", { Name = "Head", Size = UDim2.new(1, 0, 0, 44), BackgroundColor3 = HEAD, BorderSizePixel = 0, ZIndex = 52 }, p)
	mk("Frame", { Size = UDim2.new(1, 0, 0, 4), Position = UDim2.new(0, 0, 1, -4), BackgroundColor3 = HEAD_D, BorderSizePixel = 0, ZIndex = 52 }, head)
	text(head, title, UDim2.new(1, -60, 1, -4), UDim2.fromOffset(16, 0), 26, WHITE, { Name = "Title", ZIndex = 53, TextStrokeTransparency = 0 })
	local x = button(head, "X", UDim2.fromOffset(32, 30), UDim2.new(1, -40, 0, 6), C.red, 18)
	x.TextColor3 = WHITE
	x.ZIndex = 53
	x.Activated:Connect(function() Audio.play("close"); closeModal() end)
	local body = mk("Frame", { BackgroundTransparency = 1, Size = UDim2.new(1, -24, 1, -60), Position = UDim2.fromOffset(12, 52), ZIndex = 52 }, p)
	return body
end

local function zfix(root2)
	for _, d in root2:GetDescendants() do if d:IsA("GuiObject") and d.ZIndex < 53 then d.ZIndex = d.ZIndex + 54 end end
end

local function dailyNext()
	local today = math.floor(os.time() / 86400)
	if St.daily.last == today then return nil, St.daily.streak end
	if St.daily.last == today - 1 then return St.daily.streak % 7 + 1, St.daily.streak end
	return 1, St.daily.streak
end

local function bar(parent, pos, size, frac, col)
	local b = mk("Frame", { BackgroundColor3 = PANEL_DD, BorderSizePixel = 0, Size = size, Position = pos }, parent)
	mk("UIStroke", { Color = INK, Thickness = 2 }, b)
	local f = mk("Frame", { BackgroundColor3 = col or MONEY, BorderSizePixel = 0, Size = UDim2.new(math.clamp(frac, 0, 1), 0, 1, 0) }, b)
	return b, f
end

-- ------------------------------------------------------------ modals
function UI.openPond()
	local body = openModal("Your Pond", 480, 470)
	local lvl = St.hall
	text(body, Config.HALL[lvl].name, UDim2.new(1, 0, 0, 34), UDim2.fromOffset(0, 0), 30, GOLD, { TextXAlignment = Enum.TextXAlignment.Center })
	text(body, Config.HALL[lvl].story, UDim2.new(1, -20, 0, 56), UDim2.fromOffset(10, 36), 14, TXT, { TextWrapped = true, TextYAlignment = Enum.TextYAlignment.Top, TextXAlignment = Enum.TextXAlignment.Center })
	local list = mk("Frame", { BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 6 * 44), Position = UDim2.fromOffset(0, 98) }, body)
	mk("UIListLayout", { Padding = UDim.new(0, 4) }, list)
	for i, h in Config.HALL do
		local row = box(list, UDim2.new(1, 0, 0, 40), nil, if i == lvl then HEAD_D elseif i < lvl then PANEL_D else PANEL_DD)
		text(row, i .. ". " .. h.name, UDim2.new(0.55, 0, 0, 20), UDim2.fromOffset(10, 2), 17, if i <= lvl then TXT else TXT2)
		text(row, h.unlocks, UDim2.new(1, -120, 0, 14), UDim2.fromOffset(10, 22), 11, TXT2)
		local st = if i < lvl then "BUILT" elseif i == lvl then "NOW" else fmt(h.cost)
		text(row, st, UDim2.fromOffset(100, 40), UDim2.new(1, -108, 0, 0), 16, if i > lvl and St.crumbs >= h.cost then GREENTXT elseif i == lvl then GOLD else TXT2, { TextXAlignment = Enum.TextXAlignment.Right })
	end
	if lvl < #Config.HALL then
		local c = Rules.hallCost(lvl + 1)
		local b = moneyBtn(body, "Grow the pond  -  " .. fmt(c), UDim2.new(1, 0, 0, 46), UDim2.new(0, 0, 1, -50), St.crumbs >= c, 22)
		b.Activated:Connect(function() if St.crumbs >= c then act("hallUp"); Audio.play("hall"); closeModal() else Audio.play("alert"); UI.toast("Not enough food yet.", true) end end)
	else
		text(body, "Your pond is fully grown.", UDim2.new(1, 0, 0, 40), UDim2.new(0, 0, 1, -46), 20, GOLD, { TextXAlignment = Enum.TextXAlignment.Center })
	end
	zfix(body)
end

function UI.openStory()
	local body = openModal("The Pond's Story", 520, 540)
	-- chapter strip: one cell per pond tier
	local strip = mk("Frame", { BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 46) }, body)
	mk("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 4) }, strip)
	for i, h in Config.HALL do
		local cell = box(strip, UDim2.new(1 / #Config.HALL, -4, 1, 0), nil, if i == St.hall then HEAD_D elseif i < St.hall then PANEL_D else PANEL_DD)
		text(cell, tostring(i), UDim2.new(1, 0, 0, 22), UDim2.fromOffset(0, 1), 20, if i <= St.hall then GOLD else TXT2, { TextXAlignment = Enum.TextXAlignment.Center })
		text(cell, h.name, UDim2.new(1, -2, 0, 18), UDim2.fromOffset(1, 25), 10, if i <= St.hall then TXT else TXT2, { TextXAlignment = Enum.TextXAlignment.Center })
	end
	-- current chapter
	local chap = box(body, UDim2.new(1, 0, 0, 92), UDim2.fromOffset(0, 54), PANEL_D)
	text(chap, "CHAPTER " .. St.hall .. "  -  " .. Config.HALL[St.hall].name:upper(), UDim2.new(1, -20, 0, 20), UDim2.fromOffset(10, 6), 16, GOLD)
	text(chap, Config.HALL[St.hall].story, UDim2.new(1, -20, 0, 60), UDim2.fromOffset(10, 28), 15, TXT, { TextWrapped = true, TextYAlignment = Enum.TextYAlignment.Top })
	-- numbers so far
	local day = math.floor(St.clock / Config.DAY) + 1
	text(body, ("Day %d, %s   |   %s taps   |   %d fish   |   %d chased off"):format(day, World.SEASONS[World.seasonOf(St.clock)], fmt(St.taps), Rules.fishTotal(St), St.repelled or 0),
		UDim2.new(1, 0, 0, 20), UDim2.fromOffset(0, 152), 13, TXT2, { TextXAlignment = Enum.TextXAlignment.Center })
	-- the journal itself, newest first, grouped by day
	local sc = mk("ScrollingFrame", { BackgroundTransparency = 1, Size = UDim2.new(1, 0, 1, -182), Position = UDim2.fromOffset(0, 178), CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y,
		ScrollBarThickness = 6, BorderSizePixel = 0, ScrollBarImageColor3 = GOLD }, body)
	mk("UIListLayout", { Padding = UDim.new(0, 5), SortOrder = Enum.SortOrder.LayoutOrder }, sc)
	local order = 0
	if #St.chron == 0 then
		text(sc, "Your story has not begun yet. Tap the water, and the pond will start to remember.", UDim2.new(1, -14, 0, 0), nil, 16, TXT2, { TextWrapped = true, AutomaticSize = Enum.AutomaticSize.Y })
	end
	local lastDay
	for i, e in St.chron do
		if e.d ~= lastDay then
			lastDay = e.d
			local hd = text(sc, "DAY " .. e.d .. "  -  " .. World.SEASONS[(math.floor((e.d - 1) / 3)) % 4 + 1], UDim2.new(1, -14, 0, 20), nil, 14, GOLD)
			order += 1; hd.LayoutOrder = order
			mk("Frame", { BackgroundColor3 = GOLD, BackgroundTransparency = 0.6, BorderSizePixel = 0, Size = UDim2.new(1, 0, 0, 2), Position = UDim2.new(0, 0, 1, -2) }, hd)
		end
		order += 1
		local row = mk("Frame", { BackgroundTransparency = 1, Size = UDim2.new(1, -14, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, LayoutOrder = order }, sc)
		mk("Frame", { BackgroundColor3 = if i == 1 then GOLD else HEAD, BorderSizePixel = 0, Size = UDim2.fromOffset(8, 8), Position = UDim2.fromOffset(2, 6) }, row)
		text(row, e.t, UDim2.new(1, -22, 0, 0), UDim2.fromOffset(20, 0), 15, if i == 1 then WHITE else TXT, { TextWrapped = true, AutomaticSize = Enum.AutomaticSize.Y })
	end
	zfix(body)
end

function UI.openDaily()
	local body = openModal("Daily Gifts", 560, 270)
	local nextDay, streak = dailyNext()
	local row = mk("Frame", { BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 104) }, body)
	mk("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 6) }, row)
	for i, d in Config.DAILY do
		local done = (nextDay == nil and i <= streak) or (nextDay ~= nil and i < nextDay and St.daily.last == math.floor(os.time() / 86400) - 1)
		local cell = box(row, UDim2.fromOffset(68, 102), nil, if i == nextDay then HEAD_D else PANEL_D)
		text(cell, "Day " .. i, UDim2.new(1, 0, 0, 16), UDim2.fromOffset(0, 4), 14, if i == nextDay then GOLD else TXT, { TextXAlignment = Enum.TextXAlignment.Center })
		ic(cell, if d.kind == "pearls" then "gem" elseif d.kind == "boost" then "bolt" else "bread", 30, UDim2.new(0.5, -15, 0, 24), if d.kind == "pearls" then "blue" else "gold")
		text(cell, d.label, UDim2.new(1, -4, 0, 36), UDim2.fromOffset(2, 58), 11, TXT2, { TextWrapped = true, TextXAlignment = Enum.TextXAlignment.Center, TextYAlignment = Enum.TextYAlignment.Top })
		if done then text(cell, "OK", UDim2.fromScale(1, 1), nil, 24, GREENTXT, { TextXAlignment = Enum.TextXAlignment.Center, BackgroundTransparency = 0.45, BackgroundColor3 = INK }) end
	end
	local b = button(body, if nextDay then "Claim today's gift" else "Come back tomorrow", UDim2.new(1, 0, 0, 46), UDim2.new(0, 0, 1, -52), if nextDay then GOLD else PANEL_D, 22)
	b.Activated:Connect(function() if nextDay then act("daily"); closeModal() end end)
	zfix(body)
end

function UI.openSettings()
	local body = openModal("Settings", 460, 380)
	local function toggle(y, label, key, on, apply)
		local b = button(body, label .. ":  " .. (if on then "ON" else "OFF"), UDim2.new(1, 0, 0, 42), UDim2.fromOffset(0, y), if on then HEAD else PANEL_D, 20)
		b.TextColor3 = WHITE
		b.Activated:Connect(function()
			on = not on
			b.Text = label .. ":  " .. (if on then "ON" else "OFF"); b.BackgroundColor3 = if on then HEAD else PANEL_D
			apply(on); act("setting", key, on)
		end)
	end
	toggle(0, "Sound effects", "sfx", Audio.sfx, function(v) St.sfx = v; Audio.setSfx(v) end)
	toggle(50, "Music", "music", Audio.music, function(v) St.music = v; Audio.setMusic(v) end)
	text(body, "HOW TO PLAY", UDim2.new(1, 0, 0, 24), UDim2.fromOffset(0, 112), 20, GOLD)
	text(body, "Tap the water to feed the fish. Fish make food for you, even while you are away.\n\nSpend food in Discoveries on the right: new fish, lily pads, charms and defenses. " .. (if touchOnly then "Pick something, tap where it should go, then press Place." else "Hover anywhere on the island and click to place things.") .. "\n\nFishermen sneak in to steal fish. Tap them to shoo them off, and build fences, scarecrows and towers to keep them away.\n\n" .. (if touchOnly then "Pinch to zoom, drag to look around." else "Scroll to zoom, drag to look around.") .. "",
		UDim2.new(1, 0, 0, 220), UDim2.fromOffset(0, 138), 14, TXT, { TextWrapped = true, TextYAlignment = Enum.TextYAlignment.Top })
	zfix(body)
end

-- "While you were away"
function UI.openWelcome(w)
	local body = openModal("While you were away", 540, 480)
	local banner = mk("Frame", { Size = UDim2.new(1, 0, 0, 160), BackgroundColor3 = Color3.fromRGB(66, 48, 130), BorderSizePixel = 0 }, body)
	mk("UIGradient", { Color = ColorSequence.new(Color3.fromRGB(52, 40, 116), Color3.fromRGB(244, 156, 96)), Rotation = 90 }, banner)
	mk("UIStroke", { Color = GOLD, Thickness = 2 }, banner)
	local mins = math.floor(w.away / 60)
	text(banner, ("Your pond kept working for %d h %d min."):format(mins // 60, mins % 60), UDim2.new(1, 0, 0, 24), UDim2.fromOffset(0, 12), 17, WHITE, { TextXAlignment = Enum.TextXAlignment.Center, TextStrokeTransparency = 0 })
	ic(banner, "bread", 56, UDim2.new(0.5, -170, 0, 52), "cream")
	text(banner, "+" .. fmt(w.earned), UDim2.fromOffset(300, 56), UDim2.new(0.5, -105, 0, 50), 44, GREENTXT, { TextXAlignment = Enum.TextXAlignment.Left, TextStrokeTransparency = 0 })
	text(banner, "FOOD", UDim2.new(1, 0, 0, 22), UDim2.fromOffset(0, 120), 20, WHITE, { TextXAlignment = Enum.TextXAlignment.Center, TextStrokeTransparency = 0 })
	local cap = w.cap or Config.OFFLINE_CAP
	local filled = math.min(w.away, cap)
	text(body, ("Pond stores: %.1f of %d h filled"):format(filled / 3600, cap // 3600), UDim2.fromOffset(290, 24), UDim2.fromOffset(0, 172), 15, TXT)
	bar(body, UDim2.fromOffset(300, 176), UDim2.new(1, -300, 0, 16), filled / cap, MONEY)
	local y = 206
	local nextDay = dailyNext()
	if nextDay then
		local row = box(body, UDim2.new(1, 0, 0, 52), UDim2.fromOffset(0, y), PANEL_D)
		ic(row, "gift", 32, UDim2.fromOffset(10, 10), "gold")
		text(row, "Your day " .. nextDay .. " gift is waiting.", UDim2.new(1, -170, 1, 0), UDim2.fromOffset(52, 0), 17, TXT)
		local ob = button(row, "OPEN", UDim2.fromOffset(100, 36), UDim2.new(1, -108, 0, 8), GOLD, 20)
		ob.Activated:Connect(function() act("daily"); ob.Text = "DONE"; ob.BackgroundColor3 = PANEL_DD; ob.TextColor3 = TXT2 end)
		y += 60
	end
	local ps = passById("stores")
	if ps and not (St.passes and St.passes.stores) then
		local row = box(body, UDim2.new(1, 0, 0, 60), UDim2.fromOffset(0, y), PANEL_DD)
		ic(row, "star", 32, UDim2.fromOffset(10, 14), "gold")
		text(row, "With Deep Cupboard your pond works 12 h while you are away.", UDim2.new(1, -190, 1, 0), UDim2.fromOffset(52, 0), 14, TXT, { TextWrapped = true })
		local mb = moneyBtn(row, "R$ " .. ps.price, UDim2.fromOffset(96, 38), UDim2.new(1, -104, 0, 11), true, 18)
		mb.Activated:Connect(function() act("buyPass", "stores") end)
		y += 68
	end
	local b = button(body, "WELCOME BACK", UDim2.new(1, 0, 0, 54), UDim2.new(0, 0, 1, -58), GOLD, 26)
	b.Activated:Connect(function() Audio.play("coins"); closeModal() end)
	zfix(body)
end

-- Pond clubs
local clubPicking = false
local clubModal, visCard

function UI.openClub(refresh)
	local picking = not St.club or clubPicking
	local body = openModal("Pond Club", 540, if picking then 470 else 540, { silent = refresh })
	clubModal = modal
	if picking then
		text(body, if St.club then ("Switching clubs costs %s food. Your rank carries over, but the perk changes."):format(fmt(Config.CLUB_SWITCH_COST)) else "Join a club. It grows as your pond earns, and every level adds +2% food, plus a perk of its own.", UDim2.new(1, 0, 0, 40), UDim2.fromOffset(0, 0), 16, TXT, { TextWrapped = true, TextYAlignment = Enum.TextYAlignment.Top })
		for i, c in Config.CLUBS do
			local row = box(body, UDim2.new(1, 0, 0, 78), UDim2.fromOffset(0, 46 + (i - 1) * 86), PANEL_D)
			local tile = box(row, UDim2.fromOffset(58, 58), UDim2.fromOffset(10, 10), HEAD_D)
			ic(tile, c.icon, 40, UDim2.fromOffset(9, 9), "cream")
			text(row, c.name, UDim2.new(1, -250, 0, 22), UDim2.fromOffset(80, 6), 19, if St.club == c.id then GOLD else TXT)
			text(row, c.blurb, UDim2.new(1, -250, 0, 16), UDim2.fromOffset(80, 29), 12, TXT2)
			text(row, "Perk: " .. c.perk .. "  -  " .. ("%d%% "):format(c.perkPct * 100) .. c.perkText .. " per level", UDim2.new(1, -250, 0, 30), UDim2.fromOffset(80, 45), 12, GREENTXT, { TextWrapped = true, TextYAlignment = Enum.TextYAlignment.Top })
			local jb = button(row, if St.club == c.id then "JOINED" else (if St.club then "SWITCH" else "JOIN"), UDim2.fromOffset(110, 42), UDim2.new(1, -120, 0, 18), if St.club == c.id then PANEL_DD else GOLD, 20)
			if St.club ~= c.id then
				jb.Activated:Connect(function()
					local cost = if St.club then Config.CLUB_SWITCH_COST else 0
					if St.crumbs < cost then UI.toast("Switching clubs costs " .. fmt(cost) .. " food.", true); Audio.play("alert"); return end
					St.crumbs -= cost; St.club = c.id; clubPicking = false; act("club", c.id); Audio.play("win"); UI.openClub()
				end)
			end
		end
	else
		if not refresh then act("clubInfo") end
		local def
		for _, c in Config.CLUBS do if c.id == St.club then def = c end end
		local lvl = Rules.clubLevel(St)
		local tile = box(body, UDim2.fromOffset(84, 84), UDim2.fromOffset(0, 0), HEAD_D)
		ic(tile, def.icon, 60, UDim2.fromOffset(12, 12), "cream")
		text(body, def.name, UDim2.new(1, -100, 0, 36), UDim2.fromOffset(98, 2), 30, GOLD)
		text(body, def.blurb, UDim2.new(1, -100, 0, 22), UDim2.fromOffset(98, 40), 15, TXT)
		text(body, ("%s  -  Level %d of %d  -  +%d%% food"):format(Config.CLUB_RANKS[lvl + 1] or "", lvl, #Config.CLUB_STEPS, lvl * 2), UDim2.new(1, -100, 0, 22), UDim2.fromOffset(98, 62), 16, GREENTXT)
		local steps = Config.CLUB_STEPS
		local nextT = steps[lvl + 1]
		if nextT then
			local prev = if lvl > 0 then steps[lvl] else 0
			text(body, "Next rank (" .. (Config.CLUB_RANKS[lvl + 2] or "") .. "): " .. fmt(St.total) .. " / " .. fmt(nextT) .. " food earned", UDim2.new(1, 0, 0, 20), UDim2.fromOffset(0, 96), 14, TXT2)
			bar(body, UDim2.fromOffset(0, 120), UDim2.new(1, 0, 0, 18), (St.total - prev) / (nextT - prev), MONEY)
		else
			text(body, "Top rank reached. The club is proud of you.", UDim2.new(1, 0, 0, 20), UDim2.fromOffset(0, 96), 15, GOLD)
		end
		-- the club's own perk
		local perk = box(body, UDim2.new(1, 0, 0, 46), UDim2.fromOffset(0, 150), PANEL_DD)
		text(perk, "PERK  -  " .. def.perk, UDim2.new(1, -20, 0, 18), UDim2.fromOffset(10, 4), 15, GOLD)
		text(perk, ("+%d%% %s"):format(math.floor(def.perkPct * lvl * 100 + 0.5), def.perkText) .. (if lvl < #steps then ("   (+%d%% more each rank)"):format(def.perkPct * 100) else ""), UDim2.new(1, -20, 0, 18), UDim2.fromOffset(10, 23), 13, TXT)
		-- today's club tasks
		text(body, "TODAY'S CLUB TASKS", UDim2.new(1, 0, 0, 20), UDim2.fromOffset(0, 206), 16, GOLD)
		local cq = St.cq
		if not cq then
			text(body, "The club is writing today's list...", UDim2.new(1, 0, 0, 24), UDim2.fromOffset(0, 232), 15, TXT2)
		else
			for i, t in cq.tasks do
				local row = box(body, UDim2.new(1, 0, 0, 54), UDim2.fromOffset(0, 230 + (i - 1) * 58), PANEL_D)
				text(row, t.text, UDim2.new(1, -150, 0, 20), UDim2.fromOffset(10, 4), 15, if t.claimed then TXT2 else TXT)
				local pb = bar(row, UDim2.fromOffset(10, 32), UDim2.new(1, -150, 0, 14), t.progress / t.goal, if t.claimed then MONEY_OFF else MONEY)
				text(pb, fmt(t.progress) .. " / " .. fmt(t.goal), UDim2.fromScale(1, 1), nil, 11, WHITE, { TextXAlignment = Enum.TextXAlignment.Center })
				local done = t.progress >= t.goal
				local label = if t.claimed then "DONE" elseif done then "CLAIM +" .. cq.reward else "+" .. cq.reward .. " pearls"
				local cb = button(row, label, UDim2.fromOffset(116, 38), UDim2.new(1, -124, 0, 8), if done and not t.claimed then GOLD else PANEL_DD, 16)
				if done and not t.claimed then
					cb.Activated:Connect(function() Audio.play("win"); act("clubClaim", i) end)
				end
			end
			local bonus = box(body, UDim2.new(1, 0, 0, 34), UDim2.fromOffset(0, 230 + 3 * 58), if cq.bonus then HEAD_D else PANEL_DD)
			text(bonus, if cq.bonus then "Bonus chest opened today. See you tomorrow!" else "Finish all three for a bonus chest: pearls and food.", UDim2.new(1, -20, 1, 0), UDim2.fromOffset(10, 0), 14, if cq.bonus then WHITE else TXT2)
			text(body, ("Friends met: %d"):format(cq.greeted or 0), UDim2.fromOffset(200, 22), UDim2.new(0, 0, 1, -30), 15, TXT2)
		end
		local sw = button(body, "Switch club (" .. fmt(Config.CLUB_SWITCH_COST) .. " food)", UDim2.fromOffset(210, 34), UDim2.new(1, -210, 1, -36), PANEL_D, 16)
		sw.Activated:Connect(function() clubPicking = true; UI.openClub() end)
		local gb = button(body, "Guild", UDim2.fromOffset(110, 34), UDim2.new(1, -330, 1, -36), PANEL_D, 16)
		gb.Activated:Connect(function() UI.openGuild() end)
	end
	zfix(body)
end

-- shown once, after the first time the pond grows: a quiet thank-you, nothing that leaves the game
function UI.showNudge()
	if not root then return end
	local card = box(root, UDim2.fromOffset(400, 84), UDim2.new(0.5, -200, 0, 72), PANEL, "Nudge")
	card.ZIndex = 20
	mk("Frame", { BackgroundColor3 = GOLD, BorderSizePixel = 0, Size = UDim2.new(1, 0, 0, 4), Active = false, ZIndex = 21 }, card)
	local tile = box(card, UDim2.fromOffset(52, 52), UDim2.fromOffset(10, 16), HEAD_D)
	tile.ZIndex = 21
	local icon = ic(tile, "heart", 36, UDim2.fromOffset(8, 8), "red")
	if icon then icon.ZIndex = 22 end
	text(card, "Enjoying your pond?", UDim2.new(1, -150, 0, 22), UDim2.fromOffset(72, 8), 18, GOLD, { ZIndex = 21 })
	text(card, "A like and a favourite on the game page helps it grow. Thank you!", UDim2.new(1, -150, 0, 40), UDim2.fromOffset(72, 30), 13, TXT, { TextWrapped = true, TextYAlignment = Enum.TextYAlignment.Top, ZIndex = 21 })
	local ok = button(card, "Got it", UDim2.fromOffset(64, 34), UDim2.new(1, -74, 0.5, -17), GOLD, 16)
	ok.ZIndex = 21
	Audio.play("open")
	local function dismiss() if card.Parent then card:Destroy() end end
	ok.Activated:Connect(function() Audio.play("click"); dismiss() end)
	task.delay(14, dismiss)
end

function UI.onClubData()
	if clubModal and modal == clubModal and St.club and not clubPicking then UI.openClub(true) end
end

-- ------------------------------------------------------------ guilds
local guildModal
local guildTab, guildDraftName, guildDraftCode, guildSearch, guildNewPub, guildLeaveSure = "browse", "", "", "", true, false

local function textBox(parent, placeholder, size, pos, ts)
	local tb = mk("TextBox", { Size = size, Position = pos, BackgroundColor3 = PANEL_DD, BorderSizePixel = 0, Text = "", PlaceholderText = placeholder, PlaceholderColor3 = Color3.fromRGB(176, 150, 112),
		TextColor3 = TXT, Font = FONT, TextSize = ts or 18, ClearTextOnFocus = false, TextXAlignment = Enum.TextXAlignment.Left }, parent)
	mk("UIStroke", { Color = INK, Thickness = 2 }, tb)
	mk("UIPadding", { PaddingLeft = UDim.new(0, 10), PaddingRight = UDim.new(0, 10) }, tb)
	return tb
end

-- a code box that only ever holds up to maxLen digits
local function digitsOnly(tb, maxLen)
	tb:GetPropertyChangedSignal("Text"):Connect(function()
		local clean = tb.Text:gsub("%D", ""):sub(1, maxLen)
		if clean ~= tb.Text then tb.Text = clean end
	end)
end

local function listFrame(parent, y, h)
	local sf = mk("ScrollingFrame", { BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, h), Position = UDim2.fromOffset(0, y), CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y,
		ScrollBarThickness = 6, BorderSizePixel = 0 }, parent)
	mk("UIListLayout", { Padding = UDim.new(0, 5), SortOrder = Enum.SortOrder.LayoutOrder }, sf)
	return sf
end

local function chip(parent, str, pos, w, fill, col)
	local c = box(parent, UDim2.fromOffset(w, 22), pos, fill)
	text(c, str, UDim2.fromScale(1, 1), nil, 12, col or WHITE, { TextXAlignment = Enum.TextXAlignment.Center, TextStrokeTransparency = 1 })
	return c
end

local function pct(mul) return math.floor(((mul or 1) - 1) * 100 + 0.5) end

local function guildRow(sf, e, i)
	local row = box(sf, UDim2.new(1, -10, 0, 66), nil, PANEL_D)
	row.LayoutOrder = i
	local full = e.n >= e.max
	local tile = box(row, UDim2.fromOffset(48, 48), UDim2.fromOffset(9, 9), HEAD_D)
	ic(tile, "gem", 34, UDim2.fromOffset(7, 7), "cream")
	text(row, e.name, UDim2.new(1, -330, 0, 24), UDim2.fromOffset(66, 5), 19, TXT)
	text(row, ("%d / %d members   +%d%% food"):format(e.n, e.max, pct(e.mul)), UDim2.new(1, -330, 0, 16), UDim2.fromOffset(66, 29), 13, GREENTXT)
	bar(row, UDim2.fromOffset(66, 49), UDim2.new(1, -330, 0, 8), e.n / e.max, if full then MONEY_OFF else MONEY)
	if e.code then
		text(row, "CODE", UDim2.fromOffset(96, 14), UDim2.new(1, -234, 0, 7), 11, TXT2, { TextXAlignment = Enum.TextXAlignment.Center })
		local cc = box(row, UDim2.fromOffset(96, 30), UDim2.new(1, -234, 0, 24), PANEL_DD)
		text(cc, e.code, UDim2.fromScale(1, 1), nil, 20, GOLD, { TextXAlignment = Enum.TextXAlignment.Center })
	end
	local jb = button(row, if full then "FULL" else "JOIN", UDim2.fromOffset(118, 38), UDim2.new(1, -128, 0, 14), if full then PANEL_DD else GOLD, 18)
	if not full then jb.Activated:Connect(function() Audio.play("click"); act("guildJoin", e.id) end) end
end

local function buildBrowse(c)
	local sb = textBox(c, "Search by name or code", UDim2.fromOffset(436, 34), UDim2.fromOffset(0, 0), 16)
	sb.Text = guildSearch
	local rf = button(c, "Refresh", UDim2.fromOffset(130, 34), UDim2.fromOffset(446, 0), PANEL_D, 16)
	rf.Activated:Connect(function() Audio.play("click"); St.guildList = nil; act("guildList"); UI.openGuild(true) end)
	local sf = listFrame(c, 42, 372)
	local empty = text(c, "", UDim2.new(1, 0, 0, 24), UDim2.fromOffset(0, 56), 15, TXT2, { TextXAlignment = Enum.TextXAlignment.Center })
	local function fill()
		for _, ch in sf:GetChildren() do if ch:IsA("Frame") then ch:Destroy() end end
		local list = St.guildList
		if not list then empty.Text = "Looking for guilds..."; return end
		local q = guildSearch:lower()
		local shown = 0
		for i, e in list do
			if q == "" or e.name:lower():find(q, 1, true) or (e.code and e.code:find(q, 1, true)) then
				shown += 1
				guildRow(sf, e, i)
			end
		end
		empty.Text = if shown > 0 then "" elseif #list == 0 then "No public guilds yet. Be the first to found one!" else "No guilds match that."
		zfix(sf) -- rows built after the window opened still need to sit on top of it
	end
	sb:GetPropertyChangedSignal("Text"):Connect(function() guildSearch = sb.Text; fill() end)
	fill()
end

local function buildFound(c)
	text(c, "GUILD NAME", UDim2.new(1, 0, 0, 20), UDim2.fromOffset(0, 0), 15, GOLD)
	local nb = textBox(c, "3 to 20 letters, numbers or spaces", UDim2.new(1, 0, 0, 40), UDim2.fromOffset(0, 22), 19)
	nb.Text = guildDraftName
	nb:GetPropertyChangedSignal("Text"):Connect(function() guildDraftName = nb.Text end)
	text(c, "WHO CAN JOIN?", UDim2.new(1, 0, 0, 20), UDim2.fromOffset(0, 76), 15, GOLD)
	local function choice(isPub, title, sub)
		local on = guildNewPub == isPub
		local card = box(c, UDim2.new(0.5, -4, 0, 82), UDim2.new(if isPub then 0 else 0.5, if isPub then 0 else 4, 0, 98), if on then HEAD_D else PANEL_D)
		if on then card:FindFirstChildOfClass("UIStroke").Color = GOLD; card:FindFirstChildOfClass("UIStroke").Thickness = 3 end
		text(card, title, UDim2.new(1, -20, 0, 26), UDim2.fromOffset(12, 6), 21, if on then WHITE else TXT)
		text(card, sub, UDim2.new(1, -24, 0, 44), UDim2.fromOffset(12, 32), 13, if on then TXT else TXT2, { TextWrapped = true, TextYAlignment = Enum.TextYAlignment.Top })
		local hit = mk("TextButton", { Text = "", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1) }, card)
		hit.Activated:Connect(function() Audio.play("click"); guildNewPub = isPub; UI.openGuild(true) end)
	end
	choice(true, "Public", "Listed for everyone to browse. Anyone can join with one tap.")
	choice(false, "Private", "Hidden from the list. Only people with your 6 digit code can join.")
	text(c, ("Every member adds +%d%% food for the whole guild, up to %d members. You keep your club."):format(math.floor(Config.GUILD.BONUS_PER_MEMBER * 100 + 0.5), Config.GUILD.MAX_MEMBERS),
		UDim2.new(1, 0, 0, 36), UDim2.fromOffset(0, 190), 14, TXT2, { TextWrapped = true, TextYAlignment = Enum.TextYAlignment.Top })
	local can = St.crumbs >= Config.GUILD.COST
	local cb = moneyBtn(c, "FOUND GUILD   " .. fmt(Config.GUILD.COST) .. " food", UDim2.new(1, 0, 0, 52), UDim2.fromOffset(0, 240), can, 24)
	cb.Activated:Connect(function()
		local n = guildDraftName:match("^%s*(.-)%s*$") or ""
		if #n < Config.GUILD.NAME_MIN or #n > Config.GUILD.NAME_MAX then UI.toast(("Guild names are %d to %d characters."):format(Config.GUILD.NAME_MIN, Config.GUILD.NAME_MAX), true); Audio.play("alert"); return end
		if St.crumbs < Config.GUILD.COST then UI.toast("A guild costs " .. fmt(Config.GUILD.COST) .. " food to found.", true); Audio.play("alert"); return end
		Audio.play("buy"); act("guildCreate", n, guildNewPub)
	end)
	text(c, if can then "Founding is paid once, up front." else ("You need %s more food."):format(fmt(Config.GUILD.COST - St.crumbs)), UDim2.new(1, 0, 0, 20), UDim2.fromOffset(0, 298), 14, if can then TXT2 else Color3.fromRGB(255, 196, 176), { TextXAlignment = Enum.TextXAlignment.Center })
end

local function buildCode(c)
	text(c, "Got a 6 digit code from a friend? Type it here to join their guild, public or private.", UDim2.new(1, 0, 0, 40), UDim2.fromOffset(0, 0), 15, TXT, { TextWrapped = true, TextYAlignment = Enum.TextYAlignment.Top })
	local kb = textBox(c, "000000", UDim2.fromOffset(330, 64), UDim2.fromOffset(0, 50), 38)
	kb.TextXAlignment = Enum.TextXAlignment.Center
	digitsOnly(kb, 6)
	kb.Text = guildDraftCode
	kb:GetPropertyChangedSignal("Text"):Connect(function() guildDraftCode = kb.Text end)
	local jb = button(c, "JOIN", UDim2.fromOffset(236, 64), UDim2.fromOffset(340, 50), GOLD, 26)
	jb.Activated:Connect(function()
		if #guildDraftCode ~= 6 then UI.toast("Codes are 6 digits.", true); Audio.play("alert"); return end
		Audio.play("click"); act("guildJoin", guildDraftCode)
	end)
	text(c, "Public guild codes are also shown in the Browse tab.", UDim2.new(1, 0, 0, 20), UDim2.fromOffset(0, 126), 13, TXT2)
end

local function buildMine(body, g)
	local head = box(body, UDim2.new(1, 0, 0, 96), UDim2.fromOffset(0, 0), PANEL_D)
	local tile = box(head, UDim2.fromOffset(72, 72), UDim2.fromOffset(12, 12), HEAD_D)
	ic(tile, "gem", 52, UDim2.fromOffset(10, 10), "cream")
	text(head, g.name, UDim2.new(1, -290, 0, 34), UDim2.fromOffset(96, 8), 28, GOLD)
	chip(head, if g.pub then "PUBLIC" else "PRIVATE", UDim2.fromOffset(96, 46), 84, if g.pub then HEAD_D else C.red)
	chip(head, ("%d / %d MEMBERS"):format(g.n, g.max), UDim2.fromOffset(188, 46), 132, PANEL_DD, TXT)
	bar(head, UDim2.fromOffset(96, 76), UDim2.fromOffset(224, 10), g.n / g.max, MONEY)
	text(head, "+" .. pct(g.mul) .. "%", UDim2.fromOffset(190, 44), UDim2.new(1, -200, 0, 8), 38, GREENTXT, { TextXAlignment = Enum.TextXAlignment.Right })
	text(head, "food for every member", UDim2.fromOffset(190, 18), UDim2.new(1, -200, 0, 56), 13, TXT2, { TextXAlignment = Enum.TextXAlignment.Right })

	local cr = box(body, UDim2.new(1, 0, 0, 64), UDim2.fromOffset(0, 106), PANEL_DD)
	text(cr, "INVITE CODE", UDim2.fromOffset(160, 16), UDim2.fromOffset(14, 6), 12, TXT2)
	text(cr, g.code, UDim2.fromOffset(240, 36), UDim2.fromOffset(14, 22), 36, GOLD)
	text(cr, if g.pub then "Anyone can join from the Browse list. Friends can also type this code." else "Private: nobody can find this guild. Give friends this code to let them in.",
		UDim2.new(1, -290, 1, -12), UDim2.fromOffset(270, 6), 14, TXT, { TextWrapped = true, TextYAlignment = Enum.TextYAlignment.Center })

	text(body, "MEMBERS", UDim2.new(1, 0, 0, 20), UDim2.fromOffset(0, 180), 16, GOLD)
	local sf = listFrame(body, 204, 250)
	for i, m in g.members do
		local row = box(sf, UDim2.new(1, -10, 0, 38), nil, PANEL_D)
		row.LayoutOrder = i
		text(row, m.name, UDim2.new(1, -130, 1, 0), UDim2.fromOffset(12, 0), 18, if m.owner then GOLD else TXT)
		if m.owner then chip(row, "FOUNDER", UDim2.new(1, -100, 0, 8), 88, GOLD, INK) end
	end

	if g.mine then
		local pb = button(body, if g.pub then "Make private" else "Make public", UDim2.fromOffset(180, 34), UDim2.new(0, 0, 1, -38), PANEL_D, 16)
		pb.Activated:Connect(function() Audio.play("click"); act("guildPublic", not g.pub) end)
	end
	local lb = button(body, if guildLeaveSure then "Click again to leave" else "Leave guild", UDim2.fromOffset(210, 34), UDim2.new(1, -210, 1, -38), if guildLeaveSure then C.red else PANEL_D, 16)
	lb.Activated:Connect(function()
		if guildLeaveSure then guildLeaveSure = false; Audio.play("close"); St.guildList = nil; act("guildLeave"); act("guildList")
		else guildLeaveSure = true; Audio.play("click"); UI.openGuild(true) end
	end)
end

function UI.openGuild(refresh)
	local g = St.guild
	local body = openModal("Guilds", 600, 560, { silent = refresh })
	guildModal = modal
	if not refresh then
		guildLeaveSure = false
		guildTab = "browse"
		act("guildInfo")
		if not g then act("guildList") end
	end
	if g then
		buildMine(body, g)
	else
		text(body, "Join a guild to share a food bonus with its members. You can be in a club and a guild at the same time.", UDim2.new(1, 0, 0, 36), UDim2.fromOffset(0, 0), 14, TXT, { TextWrapped = true, TextYAlignment = Enum.TextYAlignment.Top })
		local tabs = { { "browse", "Browse" }, { "found", "Found a guild" }, { "code", "Enter a code" } }
		for i, t in tabs do
			local on = guildTab == t[1]
			local tb = button(body, t[2], UDim2.new(1 / 3, -4, 0, 38), UDim2.new((i - 1) / 3, if i == 1 then 0 else 2, 0, 40), if on then GOLD else PANEL_D, 18)
			tb.Activated:Connect(function() if guildTab ~= t[1] then Audio.play("click"); guildTab = t[1]; UI.openGuild(true) end end)
		end
		local c = mk("Frame", { BackgroundTransparency = 1, Size = UDim2.new(1, 0, 1, -88), Position = UDim2.fromOffset(0, 88) }, body)
		if guildTab == "browse" then buildBrowse(c) elseif guildTab == "found" then buildFound(c) else buildCode(c) end
	end
	zfix(body)
end

function UI.onGuildData()
	if guildModal and modal == guildModal then UI.openGuild(true) end
end

-- a club friend drops by: a little card with a timer and a button to greet them
function UI.showVisitor(d)
	if not root then return end
	if visCard then visCard:Destroy(); visCard = nil end
	local def
	for _, c in Config.CLUBS do if c.id == d.club then def = c end end
	local card = box(root, UDim2.fromOffset(380, 108), UDim2.new(0.5, -190, 1, -226), PANEL, "Visitor")
	card.ZIndex = 20
	visCard = card
	mk("Frame", { BackgroundColor3 = HEAD, BorderSizePixel = 0, Size = UDim2.new(1, 0, 0, 4), Active = false, ZIndex = 21 }, card)
	local tile = box(card, UDim2.fromOffset(56, 56), UDim2.fromOffset(10, 14), HEAD_D)
	tile.ZIndex = 21
	local icon = ic(tile, if def then def.icon else "heart", 40, UDim2.fromOffset(8, 8), "cream")
	if icon then icon.ZIndex = 22 end
	text(card, d.name .. " is visiting!", UDim2.new(1, -86, 0, 22), UDim2.fromOffset(76, 8), 18, GOLD, { ZIndex = 21 })
	text(card, d.line, UDim2.new(1, -86, 0, 34), UDim2.fromOffset(76, 30), 13, TXT, { TextWrapped = true, TextYAlignment = Enum.TextYAlignment.Top, ZIndex = 21 })
	local btn = button(card, "Say hello", UDim2.fromOffset(130, 30), UDim2.new(1, -140, 1, -38), GOLD, 18)
	btn.ZIndex = 21
	local tb, tf = bar(card, UDim2.fromOffset(10, 90), UDim2.new(1, -170, 0, 8), 1, GOLD)
	tb.ZIndex = 21; tf.ZIndex = 22
	TweenService:Create(tf, TweenInfo.new(d.dur, Enum.EasingStyle.Linear), { Size = UDim2.new(0, 0, 1, 0) }):Play()
	Audio.play("open")
	btn.Activated:Connect(function()
		Audio.play("click")
		act("greet")
		btn.Visible = false
	end)
	task.delay(d.dur, function()
		if visCard == card then card:Destroy(); visCard = nil end
	end)
end

function UI.visitorDone(d)
	local card = visCard
	visCard = nil
	Audio.play("win")
	if not card or not card.Parent then return end
	for _, ch in card:GetChildren() do if ch:IsA("GuiObject") then ch:Destroy() end end
	mk("Frame", { BackgroundColor3 = HEAD, BorderSizePixel = 0, Size = UDim2.new(1, 0, 0, 4), Active = false, ZIndex = 21 }, card)
	text(card, d.name, UDim2.new(1, -20, 0, 22), UDim2.fromOffset(10, 8), 18, GOLD, { ZIndex = 21 })
	text(card, d.reply, UDim2.new(1, -20, 0, 36), UDim2.fromOffset(10, 32), 13, TXT, { TextWrapped = true, TextYAlignment = Enum.TextYAlignment.Top, ZIndex = 21 })
	text(card, "+" .. fmt(d.gain) .. " food    +" .. d.pearls .. (if d.pearls > 1 then " pearls" else " pearl"), UDim2.new(1, -20, 0, 22), UDim2.fromOffset(10, 76), 16, GREENTXT, { ZIndex = 21 })
	task.delay(4.5, function() if card.Parent then card:Destroy() end end)
end

-- ------------------------------------------------------------ the Shop lives in Client.Shop
local Shop = require(script.Parent.Shop)

local function shopHelpers()
	return {
		mk = mk, box = box, text = text, ic = ic, button = button, moneyBtn = moneyBtn, bar = bar, openModal = openModal, zfix = zfix,
		avail = function() return root.AbsoluteSize.X / uiScale.Scale, root.AbsoluteSize.Y / uiScale.Scale end,
		St = St, act = act, toast = UI.toast, FONT = FONT, C = C,
		INK = INK, GOLD = GOLD, WHITE = WHITE, TXT = TXT, TXT2 = TXT2, GREENTXT = GREENTXT, MONEY = MONEY,
		PANEL = PANEL, PANEL_D = PANEL_D, PANEL_DD = PANEL_DD, HEAD = HEAD, HEAD_D = HEAD_D,
	}
end

function UI.openShop(tab) Shop.open(tab, shopHelpers()) end
function UI.shopRefresh() if Shop.shown() then Shop.refresh() end end

-- ------------------------------------------------------------ Discoveries cards
local function addHeader(parent, str, order)
	local t = text(parent, str, UDim2.new(1, -8, 0, 22), nil, 17, GOLD, { LayoutOrder = order })
	table.insert(headers, { f = t, cat = curCat })
	return t
end

local function setPrice(c, str, state)
	local on = state == "ok"
	c.price.Text = str
	c.pf.BackgroundColor3 = if state == "off" then PANEL_DD elseif on then MONEY else MONEY_OFF
	c.pfs.BackgroundColor3 = if state == "off" then PANEL_DD elseif on then MONEY_D else MONEY_OFF_D
	c.price.TextColor3 = if state == "off" then TXT2 else WHITE
	c.price.TextStrokeColor3 = if state == "off" then INK elseif on then MONEY_D else MONEY_OFF_D
	c.price.TextStrokeTransparency = if state == "off" then 0.6 else 0
end

local function addCard(parent, order, spec)
	local f = mk("TextButton", { Text = "", Size = UDim2.new(1, -8, 0, 76), BackgroundColor3 = PANEL_D, BorderSizePixel = 0, AutoButtonColor = false, LayoutOrder = order }, parent)
	mk("UIStroke", { Color = INK, Thickness = 2 }, f)
	local tile = mk("Frame", { BackgroundColor3 = PANEL, BorderSizePixel = 0, Size = UDim2.fromOffset(46, 46), Position = UDim2.fromOffset(8, 15), Active = false }, f)
	mk("UIStroke", { Color = INK, Thickness = 2 }, tile)
	local ib = ic(tile, spec.icon, 34, UDim2.fromOffset(6, 6), "cream")
	local name = text(f, spec.name, UDim2.fromOffset(134, 20), UDim2.fromOffset(62, 5), 16, TXT)
	local blurb = text(f, spec.blurb, UDim2.fromOffset(134, 44), UDim2.fromOffset(62, 28), 11, TXT2, { TextWrapped = true, TextYAlignment = Enum.TextYAlignment.Top })
	local pf = mk("Frame", { BackgroundColor3 = MONEY, BorderSizePixel = 0, Size = UDim2.fromOffset(86, 34), Position = UDim2.new(1, -94, 0.5, -17), Active = false }, f)
	mk("UIStroke", { Color = INK, Thickness = 2 }, pf)
	local pfs = mk("Frame", { BackgroundColor3 = MONEY_D, BorderSizePixel = 0, Size = UDim2.new(1, 0, 0, 4), Position = UDim2.new(0, 0, 1, -4), Active = false }, pf)
	local price = text(pf, "", UDim2.new(1, 0, 1, -2), nil, 15, WHITE, { TextXAlignment = Enum.TextXAlignment.Center, TextWrapped = true })
	local card = { f = f, name = name, price = price, pf = pf, pfs = pfs, spec = spec, ib = ib, cat = curCat, blurb = blurb }
	f.Activated:Connect(function()
		if card.locked then Audio.play("alert"); UI.toast(card.lockText or "Locked.", true) else Audio.play("click"); spec.onClick() end
	end)
	table.insert(cards, card)
end

local function afford(cost) return if St.crumbs >= cost then "ok" else "no" end

local function buildCards(parent)
	local order = 0
	local function nextOrder() order += 1; return order end
	addHeader(parent, "Your pond", nextOrder())
	addCard(parent, nextOrder(), { icon = "waves", name = "Grow the pond", blurb = "Unlocks new fish, items and a bigger pond.", onClick = function() UI.openPond() end,
		refresh = function(c)
			if St.hall >= #Config.HALL then c.name.Text = Config.HALL[St.hall].name; setPrice(c, "MAX", "off"); return end
			c.name.Text = "Next: " .. Config.HALL[St.hall + 1].name
			local cost = Rules.hallCost(St.hall + 1)
			setPrice(c, fmt(cost), afford(cost))
		end })
	addCard(parent, nextOrder(), { icon = "waves", name = "Dig wider", blurb = if touchOnly then "Tap the water's edge to dig a new bay." else "Click the water's edge to dig a new bay.", onClick = function() Controller.begin("dig") end,
		refresh = function(c)
			local n = Rules.expansions(St) + 1
			local max = Config.HALL[St.hall].expansions
			c.locked = n > max
			c.lockText = "Grow your pond to dig any wider."
			c.name.Text = ("Dig wider (%d/%d)"):format(n - 1, max)
			if n > max then setPrice(c, "Grow pond", "off") else
				local cost = Rules.expandCost(n)
				setPrice(c, fmt(cost), afford(cost))
			end
		end })
	addCard(parent, nextOrder(), { icon = "bread", name = "Bread", blurb = "More food from every tap.", onClick = function() act("buyBread"); Audio.play("buy") end,
		refresh = function(c)
			local cost = Rules.breadCost(St.bread)
			c.name.Text = "Bread lv " .. St.bread
			if St.bread >= 60 then setPrice(c, "MAX", "off") else setPrice(c, fmt(cost), afford(cost)) end
		end })
	curCat = "Fish"
	addHeader(parent, "Fish", nextOrder())
	for _, id in Config.FISH_ORDER do
		local d = Config.FISH[id]
		addCard(parent, nextOrder(), { icon = d.icon, name = d.name, blurb = d.blurb .. " Food/s each: " .. d.rate, onClick = function() act("buyFish", id); Audio.play("buy") end,
			refresh = function(c)
				local owned = St.fish[id] or 0
				c.locked = St.hall < d.hall
				c.lockText = "Grow your pond into a " .. Config.HALL[d.hall].name .. " first."
				c.name.Text = d.name .. (if owned > 0 then " x" .. owned else "")
				local cost = Rules.fishCost(id, owned)
				if c.locked then setPrice(c, "Pond " .. d.hall, "off")
				elseif Rules.roomUsed(St) + d.room > Rules.roomMax(St) then setPrice(c, "No room", "no")
				else setPrice(c, fmt(cost), afford(cost)) end
			end })
	end
	for _, group in { "Pond", "Charm", "Defense" } do
		curCat = group
		addHeader(parent, if group == "Defense" then "Defenses against fishermen" elseif group == "Pond" then "Pond items" else "Charms (more food)", nextOrder())
		for _, id in Config.ITEM_ORDER do
			local d = Config.ITEMS[id]
			if d.group == group then
				addCard(parent, nextOrder(), { icon = d.icon, name = d.name, blurb = d.blurb, onClick = function() Controller.begin("place", id) end,
					refresh = function(c)
						local n = Rules.count(St, id)
						local max = Rules.itemMax(St, id)
						c.locked = St.hall < d.hall or n >= max
						c.lockText = if St.hall < d.hall then "Grow your pond into a " .. Config.HALL[d.hall].name .. " first." else "You have as many as your pond allows."
						c.name.Text = d.name .. (if n > 0 then " " .. n .. "/" .. max else "")
						local cost = Rules.itemCost(id, n)
						if St.hall < d.hall then setPrice(c, "Pond " .. d.hall, "off")
						elseif n >= max then setPrice(c, "MAX", "off")
						else setPrice(c, fmt(cost), afford(cost)) end
					end })
			end
		end
	end
end

-- ------------------------------------------------------------ dock
local function dockButton(parent, iconName, label, order, onClick, fill)
	local b = mk("TextButton", { Text = "", Size = UDim2.fromOffset(62, 66), BackgroundColor3 = PANEL, BorderSizePixel = 0, AutoButtonColor = true, LayoutOrder = order }, parent)
	mk("UIStroke", { Color = INK, Thickness = 2 }, b)
	mk("Frame", { BackgroundColor3 = HEAD, BorderSizePixel = 0, Size = UDim2.new(1, 0, 0, 3), Active = false }, b)
	ic(b, iconName, 30, UDim2.new(0.5, -15, 0, 7), fill)
	local lab = text(b, label, UDim2.new(1, 0, 0, 14), UDim2.new(0, 0, 1, -18), 12, TXT, { TextXAlignment = Enum.TextXAlignment.Center })
	b.Activated:Connect(function() Audio.play("click"); onClick() end)
	local rec = { b = b, lab = lab, base = label }
	table.insert(dockBtns, rec)
	return rec
end

-- ------------------------------------------------------------ refresh
function UI.refresh()
	if not gui then return end
	statCrumbs.Text = fmt(St.crumbs)
	local r = Rules.rate(St)
	statRate.Text = "+" .. Util.rate(r) .. " food/s" .. (if Rules.boostOn(St) then "  x2!" else "")
	statPearls.Text = tostring(St.pearls)
	statRoom.Text = Rules.roomUsed(St) .. "/" .. Rules.roomMax(St)
	if shopTag then
		local p1 = Config.PASSES[1]
		local sale = p1.was and p1.was > p1.price and not (St.passes and St.passes[p1.key])
		local pct = if sale then math.floor((1 - p1.price / p1.was) * 100 + 0.5) else 0
		shopTag.Text = if sale then "x2 FOOD " .. (if pct == 50 then "HALF PRICE" else pct .. "% OFF") else "PASSES + BOOSTS"
	end
	statDay.Text = "Day " .. (math.floor(St.clock / Config.DAY) + 1) .. "  -  " .. World.SEASONS[World.seasonOf(St.clock)] .. (if Rules.nightK(St.clock) > 0.5 then "  (night)" else "")
	if St.hall < #Config.HALL then
		statPond.Text = Config.HALL[St.hall].name .. "  >  " .. Config.HALL[St.hall + 1].name
		pondFill.Size = UDim2.new(math.clamp(St.crumbs / Rules.hallCost(St.hall + 1), 0, 1), 0, 1, 0)
	else
		statPond.Text = Config.HALL[St.hall].name .. "  (max)"
		pondFill.Size = UDim2.fromScale(1, 1)
	end
	for _, c in cards do
		c.locked = false
		c.spec.refresh(c)
		c.f.BackgroundColor3 = if c.locked then PANEL_DD else PANEL_D
		if c.ib then c.ib.ImageTransparency = if c.locked then 0.55 else 0 end
		c.name.TextColor3 = if c.locked then TXT2 else TXT
	end
	local g = Config.GOALS[St.goal]
	if g then
		local v = math.min(Rules.stats(St)[g.stat] or 0, g.target)
		goalText.Text = g.text .. "  (" .. fmt(v) .. "/" .. fmt(g.target) .. ")"
		goalFill.Size = UDim2.new(v / g.target, 0, 1, 0)
		goalBtn.Visible = v >= g.target
		goalBtn.Text = "Claim +" .. fmt(g.reward)
	else
		goalText.Text = "All goals complete. The pond is yours."; goalFill.Size = UDim2.fromScale(1, 1); goalBtn.Visible = false
	end
	if evLabel then
		local parts = {}
		local function secs(t) return if t > 120 then math.ceil(t / 60) .. "m" else math.ceil(t) .. "s" end
		local on = St.boostUntil - St.clock
		if on > 0 then table.insert(parts, "Golden light x2  " .. secs(on)) end
		for _, p in Config.POWERS do
			local left = (St.active[p.id] or 0) - St.clock
			if left > 0 then table.insert(parts, p.name .. "  " .. secs(left)) end
		end
		evLabel.Text = table.concat(parts, "   |   ")
	end
	for _, d in dockBtns do
		if d.timerFn then
			local txt, active = d.timerFn()
			d.lab.Text = txt
			d.b.BackgroundColor3 = if active == "on" then HEAD elseif active == "cd" then PANEL_DD else PANEL
		end
	end
end

function UI.setTab(name)
	for _, c in cards do c.f.Visible = c.cat == name end
	for _, h in headers do h.f.Visible = h.cat == name end
	for n, b in tabBtns do
		b.BackgroundColor3 = if n == name then GOLD else PANEL_D
		b.TextColor3 = if n == name then INK else TXT
	end
end

function UI.setShop(open)
	panelOpen = open
	panel.Visible = open
	panelTog.Visible = not open
	World.insetRight = if open then 320 * uiScale.Scale else 0
	World.fit(true)
end

function UI.init(ctx)
	St, act = ctx.St, ctx.act
	St.passes = St.passes or {}
	gui = mk("ScreenGui", { Name = "PondHUD", IgnoreGuiInset = true, ResetOnSpawn = false, DisplayOrder = 5, ZIndexBehavior = Enum.ZIndexBehavior.Sibling }, Players.LocalPlayer:WaitForChild("PlayerGui"))
	if touchOnly then gui.ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets end
	root = mk("Frame", { BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1) }, gui)
	uiScale = mk("UIScale", { Scale = 1 }, root)
	local function rescale()
		local vp = gui.AbsoluteSize
		local sc = math.clamp(vp.Y / 760, 0.7, 1.5)
		if touchOnly then sc = math.clamp(math.min(vp.Y / 430, vp.X / 920), 0.6, 1.25) end
		uiScale.Scale = sc
		root.Size = UDim2.fromScale(1 / sc, 1 / sc)
		World.insetRight = if panelOpen then 320 * sc else 0
	end
	gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(function() rescale(); World.fit(false) end)
	rescale()

	-- resources
	local stats = box(root, UDim2.fromOffset(252, 132), UDim2.fromOffset(10, if touchOnly then 52 else 62), PANEL, "Stats")
	mk("Frame", { BackgroundColor3 = HEAD, BorderSizePixel = 0, Size = UDim2.new(1, 0, 0, 4), Active = false }, stats)
	ic(stats, "bread", 40, UDim2.fromOffset(8, 10), "cream")
	statCrumbs = text(stats, "0", UDim2.fromOffset(190, 30), UDim2.fromOffset(54, 8), 30, TXT)
	statRate = text(stats, "", UDim2.fromOffset(190, 18), UDim2.fromOffset(54, 38), 15, GREENTXT)
	ic(stats, "gem", 22, UDim2.fromOffset(10, 62), "blue")
	statPearls = text(stats, "0", UDim2.fromOffset(50, 22), UDim2.fromOffset(36, 62), 17, TXT)
	ic(stats, "fish", 22, UDim2.fromOffset(100, 62), "cream")
	statRoom = text(stats, "", UDim2.fromOffset(90, 22), UDim2.fromOffset(126, 62), 16, TXT)
	statPond = text(stats, "", UDim2.fromOffset(236, 16), UDim2.fromOffset(10, 86), 13, TXT)
	local pb, pf = bar(stats, UDim2.fromOffset(10, 104), UDim2.fromOffset(232, 10), 0, MONEY)
	pondFill = pf
	statDay = text(stats, "", UDim2.fromOffset(236, 14), UDim2.fromOffset(10, 116), 12, TXT2)

	-- goal
	local goal = box(root, UDim2.fromOffset(420, 54), UDim2.new(0.5, -210, 0, if touchOnly then 2 else 8), PANEL, "Goal")
	mk("Frame", { BackgroundColor3 = HEAD, BorderSizePixel = 0, Size = UDim2.new(1, 0, 0, 4), Active = false }, goal)
	goalText = text(goal, "", UDim2.fromOffset(280, 24), UDim2.fromOffset(10, 6), 14, TXT, { TextWrapped = true })
	local gb, gf = bar(goal, UDim2.fromOffset(10, 34), UDim2.fromOffset(280, 12), 0, MONEY)
	goalBar, goalFill = gb, gf
	goalBtn = button(goal, "Claim", UDim2.fromOffset(112, 38), UDim2.new(1, -120, 0, 8), GOLD, 17)
	goalBtn.Visible = false
	goalBtn.Activated:Connect(function() act("claimGoal"); Audio.play("win") end)

	-- toasts
	toastBox = mk("Frame", { BackgroundTransparency = 1, Size = UDim2.fromOffset(520, 160), Position = UDim2.new(0.5, -260, 0, 74), Active = false }, root)
	mk("UIListLayout", { Padding = UDim.new(0, 4), HorizontalAlignment = Enum.HorizontalAlignment.Center, SortOrder = Enum.SortOrder.LayoutOrder }, toastBox)

	-- Discoveries panel
	panel = box(root, UDim2.new(0, 302, 1, -166), UDim2.new(1, -312, 0, 8), PANEL, "Discoveries")
	local ph = mk("Frame", { Size = UDim2.new(1, 0, 0, 40), BackgroundColor3 = HEAD, BorderSizePixel = 0 }, panel)
	mk("Frame", { Size = UDim2.new(1, 0, 0, 4), Position = UDim2.new(0, 0, 1, -4), BackgroundColor3 = HEAD_D, BorderSizePixel = 0 }, ph)
	text(ph, "Discoveries", UDim2.new(1, -50, 1, -4), UDim2.fromOffset(12, 0), 24, WHITE, { TextStrokeTransparency = 0 })
	local xb = button(ph, "-", UDim2.fromOffset(28, 28), UDim2.new(1, -34, 0, 5), PANEL_D, 18)
	xb.Activated:Connect(function() Audio.play("close"); UI.setShop(false) end)
	local tabRow = mk("Frame", { BackgroundTransparency = 1, Size = UDim2.new(1, -10, 0, 30), Position = UDim2.fromOffset(5, 46) }, panel)
	mk("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 4) }, tabRow)
	for _, t in { { "Pond", "Pond" }, { "Fish", "Fish" }, { "Charm", "Charm" }, { "Defense", "Guard" } } do
		local tb = button(tabRow, t[2], UDim2.fromOffset(68, 30), UDim2.new(), PANEL_D, 15)
		tb.Activated:Connect(function() Audio.play("click"); UI.setTab(t[1]) end)
		tabBtns[t[1]] = tb
	end
	local sc = mk("ScrollingFrame", { BackgroundTransparency = 1, Size = UDim2.new(1, -10, 1, -86), Position = UDim2.fromOffset(5, 80), CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y,
		ScrollBarThickness = 6, BorderSizePixel = 0, ScrollBarImageColor3 = GOLD }, panel)
	mk("UIListLayout", { Padding = UDim.new(0, 5), SortOrder = Enum.SortOrder.LayoutOrder }, sc)
	buildCards(sc)
	UI.setTab("Pond")
	panelTog = button(root, "Discoveries", UDim2.fromOffset(150, 36), UDim2.new(1, -160, 0, 8), HEAD, 17)
	panelTog.TextColor3 = WHITE
	panelTog.Visible = false
	panelTog.Activated:Connect(function() Audio.play("click"); UI.setShop(true) end)

	-- camera buttons
	local camBox = mk("Frame", { BackgroundTransparency = 1, Size = UDim2.fromOffset(46, 150), Position = UDim2.new(0, 10, 1, -170) }, root)
	mk("UIListLayout", { Padding = UDim.new(0, 4) }, camBox)
	local function camBtn(label, fn)
		local b = button(camBox, label, UDim2.fromOffset(46, 46), UDim2.new(), PANEL, 22)
		b.TextColor3 = TXT
		b.Activated:Connect(function() Audio.play("click"); fn() end)
	end
	camBtn("+", function() World.zoomStep(1) end)
	camBtn("-", function() World.zoomStep(-1) end)
	camBtn("Fit", function() World.recenter() end)
	task.delay(2, function() UI.toast(if touchOnly then "Drag to look around. Pinch to zoom." else "Drag to look around. Scroll to zoom.") end)

	-- Shop button, bottom right
	local sb = mk("TextButton", { Text = "", Size = UDim2.fromOffset(128, 96), Position = UDim2.new(1, -140, 1, -108), BackgroundColor3 = GOLD, BorderSizePixel = 0, AutoButtonColor = true }, root)
	mk("UIStroke", { Color = INK, Thickness = 3 }, sb)
	mk("Frame", { BackgroundColor3 = Color3.fromRGB(214, 140, 40), BorderSizePixel = 0, Size = UDim2.new(1, 0, 0, 5), Position = UDim2.new(0, 0, 1, -5), Active = false }, sb)
	ic(sb, "gift", 44, UDim2.new(0.5, -22, 0, 8), "white")
	text(sb, "SHOP", UDim2.new(1, 0, 0, 30), UDim2.new(0, 0, 1, -40), 26, INK, { TextXAlignment = Enum.TextXAlignment.Center, TextStrokeTransparency = 1 })
	local tag = box(root, UDim2.fromOffset(128, 22), UDim2.new(1, -140, 1, -130), C.red)
	shopTag = text(tag, "PASSES + BOOSTS", UDim2.fromScale(1, 1), nil, 12, WHITE, { TextXAlignment = Enum.TextXAlignment.Center, TextStrokeTransparency = 0, TextScaled = true })
	mk("UITextSizeConstraint", { MaxTextSize = 12 }, shopTag)
	sb.Activated:Connect(function() Audio.play("click"); UI.openShop("foryou") end)

	-- dock
	local dock = mk("Frame", { BackgroundTransparency = 1, Size = UDim2.fromOffset(700, 66), Position = UDim2.new(0.5, 0, 1, -12), AnchorPoint = Vector2.new(0.5, 1), Name = "Dock" }, root)
	mk("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 6), HorizontalAlignment = Enum.HorizontalAlignment.Center, SortOrder = Enum.SortOrder.LayoutOrder }, dock)
	-- what is happening right now (rain, mist, frenzy, golden light) shows above the dock
	evLabel = text(root, "", UDim2.fromOffset(560, 22), UDim2.new(0.5, -280, 1, -100), 16, GOLD, { TextXAlignment = Enum.TextXAlignment.Center, TextStrokeTransparency = 0 })
	local daily = dockButton(dock, "gift", "Daily", 10, function() UI.openDaily() end, "gold")
	daily.timerFn = function() local n = dailyNext(); return if n then "Daily!" else "Daily", if n then "on" else nil end
	dockButton(dock, "scroll", "Story", 11, function() UI.openStory() end, "cream")
	dockButton(dock, "waves", "Pond", 12, function() UI.openPond() end, "cream")
	dockButton(dock, "heart", "Club", 13, function() clubPicking = false; UI.openClub() end, "red")
	dockButton(dock, "gem", "Guild", 14, function() UI.openGuild() end, "cream")
	local edit = dockButton(dock, "hammer", "Edit", 15, function() Audio.play("click"); Controller.toggleEdit() end, "gold")
	edit.timerFn = function()
		if Controller.isEdit() then return "Done", "on" end
		return "Edit", nil
	end
	dockButton(dock, "vol", "Sound", 16, function() UI.openSettings() end, "cream")

	-- the Auto Feeder pass taps the water for you
	task.spawn(function()
		while gui and gui.Parent do
			task.wait(0.9)
			if St.passes and St.passes.auto then
				local d = St.discs[1]
				if d then act("tap", d.x + math.random(-6, 6), d.y + math.random(-6, 6)) end
			end
		end
	end)

	UI.setShop(not touchOnly)
	UI.refresh()
	if St.welcome then UI.openWelcome(St.welcome) end
end

local acc = 0
function UI.update(dt)
	acc += dt
	if acc >= 0.2 then acc = 0; UI.refresh() end
end

function UI.modalOpen() return modal ~= nil end
function UI.closeModal() closeModal() end

return UI
