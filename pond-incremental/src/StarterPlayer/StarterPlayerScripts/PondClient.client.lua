--!nocheck
-- Client bootstrap: asks the server for the world, builds everything, then applies server events as they arrive.
local RS = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Players = game:GetService("Players")

local Client = RS:WaitForChild("Client")
local Shared = RS:WaitForChild("Shared")
local Config = require(Shared.Config)
local Rules = require(Shared.Rules)
local World = require(Client.World)
local Entities = require(Client.Entities)
local Audio = require(Client.Audio)
local Controller = require(Client.Controller)
local UI = require(Client.UI)
local Util = require(Client.Util)

local Remotes = RS:WaitForChild("Remotes")
local S_ev, A_ev = Remotes:WaitForChild("S"), Remotes:WaitForChild("A")

local St = nil
local ready = false
local queue = {}

local function act(name, ...) A_ev:FireServer(name, ...) end

-- loading screen
local TweenService = game:GetService("TweenService")
local PGui = Players.LocalPlayer:WaitForChild("PlayerGui")
local INK = Color3.fromRGB(43, 26, 18)
local loadGui = Instance.new("ScreenGui")
loadGui.Name = "PondLoading"; loadGui.IgnoreGuiInset = true; loadGui.ResetOnSpawn = false; loadGui.DisplayOrder = 100
loadGui.Parent = PGui
local LoadingArt = require(Client.LoadingArt)
local function mkf(class, props, parent)
	local o = Instance.new(class)
	for k, v in props do o[k] = v end
	if class == "UIStroke" and props.ApplyStrokeMode == nil and parent and (parent:IsA("TextButton") or parent:IsA("TextLabel")) then o.ApplyStrokeMode = Enum.ApplyStrokeMode.Border end
	o.Parent = parent
	return o
end
local veil = mkf("CanvasGroup", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.fromRGB(10, 24, 22), BorderSizePixel = 0 }, loadGui)
-- a dim pixel-art meadow with ponds, scaled up so the pixels stay chunky
local sceneArt = LoadingArt.scene(200, 113)
local bg = mkf("ImageLabel", { BackgroundTransparency = 1, ImageContent = Content.fromObject(sceneArt.img), ResampleMode = Enum.ResamplerMode.Pixelated, ScaleType = Enum.ScaleType.Crop,
	Size = UDim2.fromScale(1.12, 1.12), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), ImageColor3 = Color3.fromRGB(190, 200, 205) }, veil)
mkf("Frame", { BackgroundColor3 = Color3.new(0, 0, 0), BackgroundTransparency = 0.45, Size = UDim2.fromScale(1, 1), BorderSizePixel = 0 }, veil)
local function edge(rot, pos, size)
	local f = mkf("Frame", { BackgroundColor3 = Color3.new(0, 0, 0), BorderSizePixel = 0, Size = size, Position = pos }, veil)
	mkf("UIGradient", { Rotation = rot, Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.05), NumberSequenceKeypoint.new(1, 1) }) }, f)
end
edge(90, UDim2.fromScale(0, 0), UDim2.fromScale(1, 0.28))
edge(270, UDim2.fromScale(0, 0.72), UDim2.fromScale(1, 0.28))
edge(0, UDim2.fromScale(0, 0), UDim2.fromScale(0.22, 1))
edge(180, UDim2.fromScale(0.78, 0), UDim2.fromScale(0.22, 1))
-- fireflies
local flies = {}
local rng = Random.new(7)
local deco = mkf("Frame", { BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1) }, veil)
for i = 1, 30 do
	local f = mkf("Frame", { BackgroundColor3 = Color3.fromRGB(255, 236, 140), Size = UDim2.fromOffset(4, 4), BorderSizePixel = 0 }, deco)
	table.insert(flies, { f = f, x = rng:NextNumber(), y = rng:NextNumber(), ph = rng:NextNumber(0, 6) })
end
local FONT = Util.FONT
local hero = mkf("Frame", { BackgroundTransparency = 1, Size = UDim2.fromOffset(1000, 680), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5) }, veil)
local heroScale = mkf("UIScale", { Scale = 1 }, hero)
local function fitHero() heroScale.Scale = math.clamp(loadGui.AbsoluteSize.Y / 900, 0.55, 1.3) end
loadGui:GetPropertyChangedSignal("AbsoluteSize"):Connect(fitHero)
fitHero()
local function iconImg(name, px, pos, parent)
	local ok, sp = pcall(function() return require(Client.Art).icon(name, require(Client.Art).P.cream, require(Client.Art).P.ink) end)
	if ok and sp then
		return mkf("ImageLabel", { BackgroundTransparency = 1, ImageContent = Content.fromObject(sp.img), ResampleMode = Enum.ResamplerMode.Pixelated, Size = UDim2.fromOffset(px, px), Position = pos, AnchorPoint = Vector2.new(0.5, 0) }, parent)
	end
end
-- lotus + soft glow, then the big pixel logo
local glowBall = mkf("Frame", { BackgroundColor3 = Color3.fromRGB(255, 240, 170), BackgroundTransparency = 0.9, Size = UDim2.fromOffset(190, 190), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0, 60) }, hero)
mkf("UICorner", { CornerRadius = UDim.new(1, 0) }, glowBall)
local lotusArt = LoadingArt.lotus()
local lotus = mkf("ImageLabel", { BackgroundTransparency = 1, ImageContent = Content.fromObject(lotusArt.img), ResampleMode = Enum.ResamplerMode.Pixelated,
	Size = UDim2.fromOffset(lotusArt.w * 7, lotusArt.h * 7), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0, 60) }, hero)
local logoArt = LoadingArt.logo("POND")
local LOGO_SCALE = 9
local logo = mkf("ImageLabel", { BackgroundTransparency = 1, ImageContent = Content.fromObject(logoArt.img), ResampleMode = Enum.ResamplerMode.Pixelated,
	Size = UDim2.fromOffset(logoArt.w * LOGO_SCALE, logoArt.h * LOGO_SCALE), AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 110) }, hero)
local incArt = LoadingArt.logo("INCREMENTAL", { gold = true, S = 2 })
local inc = mkf("ImageLabel", { BackgroundTransparency = 1, ImageContent = Content.fromObject(incArt.img), ResampleMode = Enum.ResamplerMode.Pixelated,
	Size = UDim2.fromOffset(incArt.w * 4, incArt.h * 4), AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 404) }, hero)
-- a frog sits on the ribbon and blinks, and a few fish swim past below
local frogOpen, frogShut = LoadingArt.frog(true), LoadingArt.frog(false)
local function frogLabel(art)
	return mkf("ImageLabel", { BackgroundTransparency = 1, ImageContent = Content.fromObject(art.img), ResampleMode = Enum.ResamplerMode.Pixelated, Size = UDim2.fromOffset(art.w * 4, art.h * 4),
		AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.93, 0, 0, 24), ZIndex = 5 }, inc)
end
local frogA, frogB = frogLabel(frogOpen), frogLabel(frogShut)
frogB.Visible = false
local swimmers = {}
for i = 1, 4 do
	local f = iconImg("fish", 30 + i * 4, UDim2.new(0, 0, 0.9, 0), veil)
	if f then table.insert(swimmers, { f = f, x = rng:NextNumber(), y = 0.8 + rng:NextNumber() * 0.15, sp = 0.02 + rng:NextNumber() * 0.02, ph = rng:NextNumber(0, 6) }) end
end
-- segmented progress bar with a fish riding the front
local barBg = mkf("Frame", { BackgroundColor3 = Color3.fromRGB(44, 28, 20), Size = UDim2.fromOffset(680, 34), AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 524), BorderSizePixel = 0 }, hero)
mkf("UIStroke", { Color = Color3.fromRGB(242, 184, 75), Thickness = 3 }, barBg)
local fill = mkf("Frame", { BackgroundColor3 = Color3.fromRGB(80, 224, 70), Size = UDim2.new(0, 0, 1, 0), BorderSizePixel = 0, ZIndex = 2 }, barBg)
mkf("UIGradient", { Color = ColorSequence.new(Color3.fromRGB(170, 255, 120), Color3.fromRGB(40, 170, 60)), Rotation = 90 }, fill)
for i = 1, 19 do
	mkf("Frame", { BackgroundColor3 = Color3.fromRGB(30, 18, 12), BackgroundTransparency = 0.15, Size = UDim2.new(0, 2, 1, 0), Position = UDim2.new(i / 20, -1, 0, 0), BorderSizePixel = 0, ZIndex = 3 }, barBg)
end
local marker = iconImg("fish", 44, UDim2.new(0, 0, 0, -18), barBg)
if marker then marker.ZIndex = 4 end
local status = mkf("TextLabel", { BackgroundTransparency = 1, Text = "Waking the frogs...", Font = FONT, TextSize = 22, TextColor3 = Color3.fromRGB(255, 244, 214), Size = UDim2.fromOffset(900, 30),
	AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 570) }, hero)
mkf("UIStroke", { Color = INK, Thickness = 3, ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual }, status)
local TIPS = { "Tip: Tap the water to feed the fish.", "Tip: Fishermen sneak in at dusk. Tap them to shoo them away.", "Tip: Lily pads make room for more fish.",
	"Tip: Scroll to zoom and drag to look around the island.", "Tip: Fences and scarecrows keep anglers away.", "Tip: Come back tomorrow for a daily gift.",
	"Tip: Upgrading your pond makes it grow, and changes how it looks." }
local tip = mkf("TextLabel", { BackgroundTransparency = 1, Text = TIPS[math.random(#TIPS)], Font = FONT, TextSize = 18, TextColor3 = Color3.fromRGB(206, 240, 214), Size = UDim2.fromOffset(900, 26),
	AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 612) }, hero)
mkf("UIStroke", { Color = INK, Thickness = 2, ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual }, tip)
local skipBtn = mkf("TextButton", { Text = "SKIP", Font = FONT, TextSize = 24, TextColor3 = INK, BackgroundColor3 = Color3.fromRGB(242, 184, 75), Size = UDim2.fromOffset(120, 44),
	AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -24, 1, -24), BorderSizePixel = 0, Visible = false }, veil)
mkf("UIStroke", { Color = INK, Thickness = 3 }, skipBtn)
local loadStart, skipped, loaded = os.clock(), false, false
skipBtn.Activated:Connect(function() skipped = true; loadGui.Enabled = false end)
local progress = 0
local function setProgress(p, label)
	progress = p
	if label then status.Text = label end
	TweenService:Create(fill, TweenInfo.new(0.25), { Size = UDim2.new(p, 0, 1, 0) }):Play()
	if marker then TweenService:Create(marker, TweenInfo.new(0.25), { Position = UDim2.new(p, 0, 0, -18) }):Play() end
end
local tClock = 0
local loadConn
loadConn = RunService.Heartbeat:Connect(function(dt)
	tClock += dt
	bg.Position = UDim2.new(0.5, math.sin(tClock * 0.12) * 40, 0.5, math.cos(tClock * 0.09) * 22)
	for _, f in flies do
		f.f.Position = UDim2.fromScale(f.x + math.sin(tClock * 0.5 + f.ph) * 0.03, f.y + math.cos(tClock * 0.7 + f.ph) * 0.03)
		f.f.BackgroundTransparency = 0.2 + 0.7 * (0.5 + 0.5 * math.sin(tClock * 2 + f.ph))
	end
	logo.Position = UDim2.new(0.5, 0, 0, 110 + math.floor(math.sin(tClock * 2) * 3))
	local shut = (tClock % 3.4) < 0.16
	frogA.Visible = not shut; frogB.Visible = shut
	for _, w in swimmers do
		w.x = (w.x + w.sp * dt) % 1.2
		w.f.Position = UDim2.new(w.x - 0.1, 0, w.y + math.sin(tClock * 1.3 + w.ph) * 0.012, 0)
	end
	lotus.Position = UDim2.new(0.5, 0, 0, 60 + math.floor(math.sin(tClock * 2.4) * 3))
	glowBall.BackgroundTransparency = 0.88 + 0.06 * math.sin(tClock * 2.4)
	if not skipBtn.Visible and os.clock() - loadStart > 2 and not loaded then skipBtn.Visible = true end
end)
local function finishLoading()
	loaded = true
	setProgress(1, "Ready!")
	if loadConn then loadConn:Disconnect() end
	if skipped then loadGui:Destroy(); return end
	skipBtn.Visible = false
	local tw = TweenService:Create(veil, TweenInfo.new(0.35), { GroupTransparency = 1 })
	tw.Completed:Once(function() loadGui:Destroy() end)
	tw:Play()
end
local function stage(p, label) setProgress(p, label); task.wait(0.05) end

local handle

local function build(snap)
	stage(0.08, "Reading the pond's story...")
	local itemList = snap.items
	local items = {}
	for _, it in itemList do items[it.id] = { t = it.t, x = it.x, y = it.y, v = it.v } end
	St = snap
	St.items = items
	St.active = snap.active or {}
	St.cd = snap.cd or {}
	St.chron = snap.chron or {}
	St.fish = snap.fish or {}
	St.daily = snap.daily or { last = 0, streak = 0 }
	Rules.recount(St)

	St.passes = snap.passes or {}
	stage(0.18, "Drawing the island...")
	World.init({ discs = snap.discs, items = itemList, hall = snap.hall, clock = snap.clock })
	stage(0.6, "Setting out the shop...")
	Controller.init({ St = St, act = act })
	Controller.UI = UI
	UI.init({ St = St, act = act })
	finishLoading()
	-- everything above is what you see first; the animals and the sound wake up right behind it
	task.wait()
	Audio.init(St)
	Entities.init(St)
	Entities.onNibble = function() Audio.play("nibble") end
	ready = true

	if St.taps == 0 then UI.toast("Tap the water to feed your pond.") end
	for _, e in queue do handle(e[1], e[2]) end
	queue = {}

	RunService.RenderStepped:Connect(function(dt)
		dt = math.min(dt, 0.1)
		St.clock += dt
		St.crumbs += Rules.rate(St) * dt
		World.update(dt, St.clock)
		Entities.update(dt, St.clock)
		UI.update(dt)
	end)
end

handle = function(kind, d)
	if kind == "res" then
		St.crumbs = d.c; St.pearls = d.p; St.total = d.t; St.taps = d.taps; St.repelled = d.rep
		if math.abs(St.clock - d.clk) > 1 then St.clock = d.clk end
	elseif kind == "toast" then UI.toast(d)
	elseif kind == "deny" then UI.toast(d, true); Audio.play("alert"); Controller.onStateChanged()
	elseif kind == "chron" then table.insert(St.chron, 1, d)
	elseif kind == "fish" then St.fish = d; Entities.syncFish(d, false); Controller.onStateChanged()
	elseif kind == "fishnew" then Audio.play("buy")
	elseif kind == "bread" then St.bread = d
	elseif kind == "item+" then
		St.items[d.id] = { t = d.t, x = d.x, y = d.y, v = d.v }
		Rules.recount(St)
		World.addItem(d)
		World.refreshFlora(); Entities.refreshGlows(); Entities.refreshPopulation(); World.fit(true)
		Entities.ring(d.x, d.y, 16, 0.6); Entities.sparkle(d.x, d.y - 6); Entities.sparkle(d.x + 4, d.y - 2)
		Audio.play("place")
		Controller.onStateChanged()
	elseif kind == "item~" then
		local it = St.items[d.id]
		if it then it.x, it.y = d.x, d.y end
		World.moveItem(d.id, d.x, d.y)
		World.refreshFlora(); World.fit(true)
		Audio.play("place")
	elseif kind == "item-" then
		St.items[d.id] = nil
		Rules.recount(St)
		World.removeItem(d.id)
		World.refreshFlora(); Entities.refreshGlows(); Entities.refreshPopulation(); World.fit(true)
		if d.refund and d.refund > 0 then UI.toast("Refunded " .. Util.fmt(d.refund) .. " food") end
		Audio.play("pickup")
	elseif kind == "disc+" then
		table.insert(St.discs, d)
		World.addDisc({ x = d.x, y = d.y, r = d.r }, true)
		Entities.ring(d.x, d.y, 40, 1.1); Entities.sparkle(d.x, d.y); Entities.sparkle(d.x + 8, d.y + 4); Entities.sparkle(d.x - 8, d.y - 3)
		Entities.refreshPopulation()
		Audio.play("dig")
		Controller.onStateChanged()
	elseif kind == "hall" then
		St.hall = d.level
		World.setTier(d.level, true)
		if d.radii then
			for i, r in d.radii do if St.discs[i] then St.discs[i].r = r end end
			World.growTo(d.radii)
		end
		Entities.ring(d.x, d.y, 60, 1.4); Entities.ring(d.x, d.y, 30, 1.0); Entities.sparkle(d.x, d.y - 10); Entities.sparkle(d.x - 14, d.y - 6); Entities.sparkle(d.x + 14, d.y - 8)
		Entities.refreshPopulation()
		Audio.play("hall")
		UI.toast("Your pond grew into a " .. Config.HALL[d.level].name .. "!")
		Controller.onStateChanged()
	elseif kind == "club" then St.club = d; UI.onClubData()
	elseif kind == "guild" then
		St.guild = d or nil
		St.guildMul = if d then d.mul else nil
		UI.onGuildData()
	elseif kind == "guildlist" then St.guildList = d; UI.onGuildData()
	elseif kind == "pass" then St.passes[d] = true; UI.shopRefresh()
	elseif kind == "deal" then St.dealDay = d; UI.shopRefresh()
	elseif kind == "starter" then St.starter = true; UI.shopRefresh()
	elseif kind == "goal" then
		St.goal = d.goal
		UI.toast("Goal complete!  +" .. Util.fmt(d.reward) .. " food" .. (if d.pearls then "  +" .. d.pearls .. " pearls" else ""))
	elseif kind == "power" then St.active[d.id] = d.untilT; St.cd[d.id] = d.ready
	elseif kind == "boost" then
		St.boostUntil = d.untilT; St.boostReady = d.ready
		local secs = d.untilT - St.clock
		UI.toast("Double food for " .. (if secs >= 120 then math.ceil(secs / 60) .. " minutes!" else math.ceil(secs) .. " seconds!")); Audio.play("power")
	elseif kind == "dailyok" then
		St.daily = { last = math.floor(os.time() / 86400), streak = d.streak }
		St.boostUntil = d.boostUntil
		UI.toast("Daily gift claimed! Day " .. d.streak); Audio.play("win")
	elseif kind == "fm" then
		Entities.addFisher(d); Audio.play("alert")
	elseif kind == "fmf" then
		Entities.fisherEvent(kind, d)
		if d.scared then Audio.play("win") end
	elseif kind == "fmc" then
		Entities.fisherEvent(kind, d)
		if (d.n or 0) > 0 then Audio.play("catch") end
	elseif kind == "fms" or kind == "fmp" or kind == "fmx" then
		Entities.fisherEvent(kind, d)
	end
end

S_ev.OnClientEvent:Connect(function(kind, d)
	if kind == "full" then
		task.spawn(function()
			local ok, err = pcall(build, d)
			if not ok then
				warn("Pond build failed: " .. tostring(err))
				status.Text = "Something went wrong: " .. tostring(err)
			end
		end)
	elseif not ready then
		table.insert(queue, { kind, d })
	else
		local ok, err = pcall(handle, kind, d)
		if not ok then warn("Event " .. tostring(kind) .. " failed: " .. tostring(err)) end
	end
end)

A_ev:FireServer("ready")
