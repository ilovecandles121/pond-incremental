--!nocheck
-- Pointer handling: hover highlights, tapping the pond, and the one simple placement flow used by everything
-- (dig, Hall, items, moving): hover shows a ghost, green means go, click confirms.
local RS = game:GetService("ReplicatedStorage")
local UIS = game:GetService("UserInputService")
local Players = game:GetService("Players")
local Config = require(RS.Shared.Config)
local Geo = require(RS.Shared.Geo)
local Rules = require(RS.Shared.Rules)
local Canvas = require(script.Parent.Canvas)
local Art = require(script.Parent.Art)
local Scenery = require(script.Parent.Scenery)
local World = require(script.Parent.World)
local Entities = require(script.Parent.Entities)
local Audio = require(script.Parent.Audio)
local Util = require(script.Parent.Util)
local C = Util.C

local Controller = {}
local St, act
local mode = nil -- { kind = "place"|"dig"|"hall"|"move", id =, uid =, v = }
local mx, my = 0, 0
local ghost, ghostCircle, hoverLabel, hoverKey, hoverRing
local gui, hint, bar, popup, popupItem
local touchOnly = UIS.TouchEnabled and not UIS.MouseEnabled
local pending = nil
local lastTap = 0
local keepOn = false
local editMode = false
local warnFrame, warnYes, warnBody
local EDIT_TEXT = if touchOnly then "EDIT MODE  -  tap anything you placed to move or remove it\nPress Done when you are finished" else "EDIT MODE  -  click anything you placed to move or remove it\nRight-click, Esc or the Done button to finish"
local circleCache = {}

local function mk(class, props, parent)
	local o = Instance.new(class)
	for k, v in props do o[k] = v end
	if class == "UIStroke" and props.ApplyStrokeMode == nil and parent and (parent:IsA("TextButton") or parent:IsA("TextLabel")) then o.ApplyStrokeMode = Enum.ApplyStrokeMode.Border end
	o.Parent = parent
	return o
end

-- ------------------------------------------------------------ rules mirrored from the server (display only; the server decides)
local function itemOverlap(def, x, y, ignore)
	for uid, it in St.items do
		if uid ~= ignore then
			local od = Config.ITEMS[it.t]
			if (od.where == "water") == (def.where == "water") then
				local dx, dy = x - it.x, y - it.y
				local need = def.radius + od.radius
				if dx * dx + dy * dy < need * need * 0.8 then return true end
			end
		end
	end
	return false
end

local function validPlacement(id, x, y, ignore)
	local def = Config.ITEMS[id]
	if not Geo.inland(x, y, 8) then return false, "That is out at sea." end
	local d = Geo.dist(World.discs, x, y)
	if def.where == "water" then
		if d > -9 then return false, "Lily pads float on open water." end
	elseif def.where == "shore" then
		if d < -3 or d > 14 then return false, "This one belongs right at the water's edge." end
	else
		if d < 11 then return false, "Too close to the water. Try the meadow." end
	end
	if itemOverlap(def, x, y, ignore) then return false, "Something is already there." end
	return true
end

local function validExpand(x, y, r)
	if not Geo.inland(x, y, r + 12) then return false, "That is out at sea." end
	local d = Geo.dist(World.discs, x, y)
	if d < -12 or d > 12 then return false, "Dig along the water's edge." end
	for _, it in St.items do
		local def = Config.ITEMS[it.t]
		if def.where ~= "water" and it.t ~= "fence" then
			local dx, dy = x - it.x, y - it.y
			if dx * dx + dy * dy < (r - 1) ^ 2 and Geo.field(World.discs, it.x, it.y) < 0 then return false, def.name .. " is in the way. Move it first." end
		end
	end
	return true
end

-- fences inside the new bay get removed (server mirrors this radius)
local function fencesHit(x, y, r)
	local n, need = 0, r + 3
	for _, it in St.items do
		if it.t == "fence" then
			local dx, dy = it.x - x, it.y - y
			if dx * dx + dy * dy < need * need then n += 1 end
		end
	end
	return n
end

local function validHall(x, y)
	if not Geo.inland(x, y, Config.HALL_RADIUS + 10) then return false, "That is out at sea." end
	if Geo.dist(World.discs, x, y) < Config.HALL_RADIUS + 18 then return false, "Leave some room between the Hall and the water." end
	return true
end

-- ------------------------------------------------------------ ghost images
local function circleImage(r, filled)
	local key = r .. (filled and "f" or "o")
	local hit = circleCache[key]
	if hit then return hit end
	local size = r * 2 + 3
	local c = Canvas.new(size, size)
	local col = Canvas.rgba(255, 255, 255, 255)
	local fillc = Canvas.rgba(255, 255, 255, 70)
	for y = 0, size - 1 do
		for x = 0, size - 1 do
			local d = math.sqrt((x - r - 1) ^ 2 + (y - r - 1) ^ 2)
			if math.abs(d - r) < 0.75 and (filled or (x + y) % 3 == 0) then c:set(x, y, col)
			elseif filled and d < r then c:set(x, y, fillc) end
		end
	end
	local s = Art.fromCanvas(c, r + 1, r + 1)
	circleCache[key] = s
	return s
end

local function setCircle(r, filled, x, y, tint)
	if not ghostCircle then
		ghostCircle = mk("ImageLabel", { BackgroundTransparency = 1, ResampleMode = Enum.ResamplerMode.Pixelated, ZIndex = 2800, Active = false }, World.cam)
	end
	local s = circleImage(math.floor(r), filled)
	ghostCircle.ImageContent = Content.fromObject(s.img)
	ghostCircle.Size = UDim2.fromOffset(s.w, s.h)
	ghostCircle.Position = UDim2.fromOffset(math.floor(x - s.px), math.floor(y - s.py))
	ghostCircle.ImageColor3 = tint
	ghostCircle.Visible = true
end

local function clearGhost()
	if ghost then ghost:Destroy(); ghost = nil end
	if ghostCircle then ghostCircle.Visible = false end
end

local function clearHover()
	if hoverLabel then hoverLabel:Destroy(); hoverLabel = nil; hoverKey = nil end
	if hoverRing then hoverRing.Visible = false end
end

-- ------------------------------------------------------------ hint banner, confirm bar, item popup
local function setHint(text, ok)
	if not text then hint.Visible = false; return end
	hint.Visible = true
	hint.Text = text
	hint.TextColor3 = if ok == false then Color3.fromRGB(255, 170, 150) else C.cream
end

local function closePopup()
	if popup then popup.Visible = false end
	popupItem = nil
end

local function cost()
	if not mode then return 0 end
	if mode.kind == "place" then return Rules.itemCost(mode.id, Rules.count(St, mode.id)) end
	if mode.kind == "dig" then return Rules.expandCost(Rules.expansions(St) + 1) end
	return 0
end

local function evaluate(x, y)
	if not mode then return false end
	if mode.kind == "place" then
		local ok, why = validPlacement(mode.id, x, y)
		if not ok then return false, why end
		if St.crumbs < cost() then return false, "Not enough food yet." end
		return true
	elseif mode.kind == "move" then
		return validPlacement(mode.t, x, y, mode.uid)
	elseif mode.kind == "dig" then
		local ok, why = validExpand(x, y, Rules.expandRadius(Rules.expansions(St) + 1))
		if not ok then return false, why end
		if St.crumbs < cost() then return false, "Not enough food yet." end
		return true
	else
		return validHall(x, y)
	end
end

local function modeTitle()
	if mode.kind == "place" then return Config.ITEMS[mode.id].name .. " (" .. Util.fmt(cost()) .. " food)"
	elseif mode.kind == "move" then return "Move " .. Config.ITEMS[mode.t].name
	elseif mode.kind == "dig" then return "Dig the pond wider (" .. Util.fmt(cost()) .. " food)"
	else return "Place your Hall" end
end

local function updateGhost()
	if not mode then return end
	local wx, wy = World.toWorld(mx, my)
	wx, wy = math.floor(wx), math.floor(wy)
	if pending then wx, wy = pending.x, pending.y end
	local ok, why = evaluate(wx, wy)
	local tint = if ok then Color3.fromRGB(170, 255, 170) else Color3.fromRGB(255, 120, 110)
	if mode.kind == "dig" then
		setCircle(Rules.expandRadius(Rules.expansions(St) + 1), true, wx, wy, tint)
	else
		local id = if mode.kind == "hall" then nil else (mode.id or mode.t)
		local key = if id then Scenery.itemKey(id, mode.v) else "hall" .. St.hall
		if not ghost or ghost:GetAttribute("key") ~= key then
			if ghost then ghost:Destroy() end
			local opts = { z = 2900 }
			if id == "reeds" then opts.fw = 14; opts.fh = 22; opts.frame = 0 end
			ghost = World.sprite(key, wx, wy, opts)
			ghost:SetAttribute("key", key)
		end
		local s = Art.get(key)
		ghost.Position = UDim2.fromOffset(wx - s.px, wy - s.py)
		ghost.ImageColor3 = tint
		ghost.ImageTransparency = 0.3
		local def = id and Config.ITEMS[id]
		if def and def.scare then setCircle(def.scare.radius, false, wx, wy, Color3.fromRGB(255, 220, 140))
		elseif mode.kind == "hall" then setCircle(Config.HALL_RADIUS, false, wx, wy, tint)
		elseif ghostCircle then ghostCircle.Visible = false end
	end
	local extra = ""
	if mode.kind == "dig" then
		local n = fencesHit(wx, wy, Rules.expandRadius(Rules.expansions(St) + 1))
		if n > 0 then extra = "  (will remove " .. n .. (if n > 1 then " fences" else " fence") .. ")" end
	end
	local help = if touchOnly then (if mode.kind == "place" then "\nTap to aim, then press Place  -  Keep lets you place several" else "\nTap to aim, then press the button  -  Cancel backs out") elseif mode.kind == "place" then "\nLeft-click to place  -  Right-click or Esc to cancel  -  Hold Shift to place several" else "\nLeft-click to confirm  -  Right-click or Esc to cancel"
	setHint(modeTitle() .. extra .. (if ok then "" else "  -  " .. (why or "")) .. help, ok)
	bar.Visible = true
	bar.Confirm.Visible = touchOnly
	bar.Confirm.Text = if mode.kind == "place" then "Place" elseif mode.kind == "dig" then "Dig here" elseif mode.kind == "hall" then "Build" else "Move here"
	if bar:FindFirstChild("Keep") then
		bar.Keep.Visible = touchOnly and mode.kind == "place"
		bar.Keep.Text = if mode.multi then "Keep: ON" else "Keep: off"
		bar.Keep.BackgroundColor3 = if mode.multi then Color3.fromRGB(240, 190, 80) else C.creamD
	end
	bar.Cancel.Text = "Cancel"
	bar.Cancel.Position = if touchOnly then UDim2.fromOffset(126, 3) else UDim2.fromOffset(75, 3)
	bar.Confirm.AutoButtonColor = ok
	bar.Confirm.BackgroundColor3 = if ok then C.leaf else C.grey
end

function Controller.cancel()
	if mode and mode.kind == "move" then
		local rec = World.items[mode.uid]
		if rec and rec.label then rec.label.ImageTransparency = 0 end -- un-fade the item if the move was abandoned
	end
	mode = nil; pending = nil
	clearGhost(); setHint(nil)
	if warnFrame then warnFrame.Visible = false end
	if editMode then
		-- back to plain edit mode: keep the Done button up
		setHint(EDIT_TEXT)
		bar.Visible = true
		bar.Confirm.Visible = false
		bar.Cancel.Text = "Done"
		bar.Cancel.Position = UDim2.fromOffset(if touchOnly then 130 else 75, 3)
	else
		bar.Visible = false
		bar.Cancel.Text = "Cancel"
	end
end

local function beginInner(kind, arg, uid)
	closeP = closePopup()
	clearHover()
	pending = nil
	if kind == "place" then
		mode = { kind = "place", id = arg, v = math.random(0, 7), multi = keepOn }
	elseif kind == "move" then
		mode = { kind = "move", t = arg, uid = uid, v = (St.items[uid] and St.items[uid].v) or 0 }
		local rec = World.items[uid]
		if rec then rec.label.ImageTransparency = 0.7 end
	else
		mode = { kind = kind }
	end
	clearGhost()
	Audio.play("pickup")
	updateGhost()
end

-- on a phone: close the shop panel so the island is visible, and drop the ghost in the middle of the screen to start aiming
function Controller.begin(kind, arg, uid)
	beginInner(kind, arg, uid)
	if touchOnly then
		if Controller.UI and Controller.UI.setShop then Controller.UI.setShop(false) end
		local vp = World.gui.AbsoluteSize
		local wx, wy = World.toWorld(vp.X / 2, vp.Y / 2)
		pending = { x = math.floor(wx), y = math.floor(wy) }
		updateGhost()
	end
end

function Controller.active() return mode ~= nil end

function Controller.isEdit() return editMode end

local function resetItemColors()
	for _, rec in World.items do if rec.label then rec.label.ImageColor3 = Color3.new(1, 1, 1) end end
end

function Controller.toggleEdit()
	if editMode then
		editMode = false
		resetItemColors(); closePopup()
		Controller.cancel() -- also drops any half-finished move, hides the bar, resets the button text
		return false
	end
	Controller.cancel()
	editMode = true
	setHint(EDIT_TEXT)
	bar.Visible = true
	bar.Confirm.Visible = false
	bar.Cancel.Text = "Done"
	bar.Cancel.Position = UDim2.fromOffset(if touchOnly then 130 else 75, 3)
	return true
end

function Controller.back()
	if warnFrame and warnFrame.Visible then warnFrame.Visible = false
	elseif mode then Controller.cancel()
	elseif popupItem then closePopup()
	elseif editMode then Controller.toggleEdit()
	else closePopup() end
end

function Controller.warnFences(n, onYes)
	warnBody.Text = "Digging here will delete " .. n .. (if n > 1 then " fences." else " fence.") .. " You will have to place them again (you get half the food back)."
	warnYes.onYes = onYes
	warnFrame.Visible = true
	Audio.play("alert")
end

function Controller.onStateChanged()
	if mode and mode.kind == "place" then
		local def = Config.ITEMS[mode.id]
		if Rules.count(St, mode.id) >= Rules.itemMax(St, mode.id) then Controller.cancel(); return end
	end
	if mode then updateGhost() end
end

-- ------------------------------------------------------------ popup for placed items
local function openPopup(rec)
	popupItem = rec
	local def = Config.ITEMS[rec.t]
	local n = Rules.count(St, rec.t)
	popup.Title.Text = def.name
	popup.Blurb.Text = def.blurb
	popup.RemoveBtn.Text = "Remove (+" .. Util.fmt(math.floor(Rules.itemCost(rec.t, math.max(0, n - 1)) * 0.5)) .. ")"
	local sx, sy = World.toScreen(rec.x, rec.y - rec.h)
	local vp = gui.AbsoluteSize
	popup.Position = UDim2.fromOffset(math.clamp(sx - 90, 8, vp.X - popup.Size.X.Offset - 8), math.clamp(sy - popup.Size.Y.Offset - 4, 8, vp.Y - popup.Size.Y.Offset - 8))
	popup.Visible = true
	Audio.play("click")
end

-- ------------------------------------------------------------ input
local function hoverUpdate()
	if mode then updateGhost(); return end
	local wx, wy = World.toWorld(mx, my)
	local target, key, sil
	if Entities.fisherAt(wx, wy) then
		clearHover(); return
	end
	if World.hallAt(wx, wy) then
		key = "hall" .. World.hall.level
	else
		local it = World.itemAt(wx, wy)
		if it then key = it.key; target = it end
	end
	if key then
		if hoverRing then hoverRing.Visible = false end
		local tx, ty
		if target then tx, ty = target.x, target.y else tx, ty = World.hall.x, World.hall.y end
		if hoverKey ~= key then
			clearHover()
			local opts = { sil = true, z = 2400 }
			if target and target.sheet then opts.fw = 14; opts.fh = 22; opts.frame = 0 end
			hoverLabel = World.sprite(key, tx, ty, opts)
			hoverKey = key
		end
		hoverLabel.ImageTransparency = 0.62 + 0.12 * math.sin(os.clock() * 6)
		local s = World.silhouette(key)
		world = nil
		hoverLabel.Position = UDim2.fromOffset(math.floor(tx - s.px), math.floor(ty - s.py))
	elseif World.onWater(wx, wy) then
		if hoverLabel then clearHover() end
		if not hoverRing then
			local s = Art.get("rings")
			hoverRing = mk("ImageLabel", { BackgroundTransparency = 1, ImageContent = Content.fromObject(s.img), ResampleMode = Enum.ResamplerMode.Pixelated,
				Size = UDim2.fromOffset(84, 84), ImageRectSize = Vector2.new(84, 84), ImageRectOffset = Vector2.new(3 * 84, 0), ZIndex = 1990, Active = false, ImageTransparency = 0.55 }, World.cam)
		end
		hoverRing.Position = UDim2.fromOffset(math.floor(wx - 42), math.floor(wy - 42))
		hoverRing.Visible = true
	else
		clearHover()
	end
end

local function confirm(wx, wy)
	local ok, why = evaluate(wx, wy)
	if not ok then
		Audio.play("alert")
		if why then Controller.UI.toast(why, true) end
		return
	end
	if mode.kind == "place" then
		act("place", mode.id, wx, wy, mode.v)
		if mode.multi or UIS:IsKeyDown(Enum.KeyCode.LeftShift) or UIS:IsKeyDown(Enum.KeyCode.RightShift) then mode.v = math.random(0, 7) else Controller.cancel() end
	elseif mode.kind == "move" then
		act("move", mode.uid, wx, wy)
		local rec = World.items[mode.uid]
		if rec then rec.label.ImageTransparency = 0 end
		Controller.cancel()
	elseif mode.kind == "dig" then
		local n = fencesHit(wx, wy, Rules.expandRadius(Rules.expansions(St) + 1))
		if n > 0 then
			Controller.warnFences(n, function() act("expand", wx, wy); Controller.cancel() end)
			return
		end
		act("expand", wx, wy)
		Controller.cancel()
	elseif mode.kind == "hall" then
		act("hallPlace", wx, wy)
		Controller.cancel()
	end
	pending = nil
end

local function press(x, y)
	mx, my = x, y
	local wx, wy = World.toWorld(x, y)
	if mode then
		wx, wy = math.floor(wx), math.floor(wy)
		if touchOnly then pending = { x = wx, y = wy }; updateGhost() else confirm(wx, wy) end
		return
	end
	closeP = closePopup()
	local f = Entities.fisherAt(wx, wy)
	if f then act("shoo", f.id); Audio.play("shoo"); return end
	if World.hallAt(wx, wy) then Audio.play("click"); Controller.UI.openHall(); return end
	local it = World.itemAt(wx, wy)
	if it then openPopup(it); return end
	if World.onWater(wx, wy) and not editMode then
		local now = os.clock()
		if now - lastTap < Config.TAP_COOLDOWN then return end
		lastTap = now
		local v = Rules.tapValue(St)
		local gain = v + (if Rules.fishTotal(St) > 0 then v * 0.6 else 0)
		St.crumbs += gain
		St.taps += 1
		act("tap", wx, wy)
		Entities.tapEffect(wx, wy, gain)
		Audio.tap()
	end
end

function Controller.init(ctx)
	St, act = ctx.St, ctx.act
	gui = mk("ScreenGui", { Name = "PondPlace", IgnoreGuiInset = true, ResetOnSpawn = false, DisplayOrder = 8, ZIndexBehavior = Enum.ZIndexBehavior.Sibling }, Players.LocalPlayer:WaitForChild("PlayerGui"))
	if touchOnly then gui.ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets end
	hint = mk("TextLabel", { BackgroundColor3 = C.ink, BackgroundTransparency = 0.25, Size = UDim2.new(1, -24, 0, 56), AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, if touchOnly then 52 else 74), TextWrapped = true, Font = Util.FONT,
		TextSize = if touchOnly then 14 else 16, TextColor3 = C.cream, Visible = false, Text = "", BorderSizePixel = 0 }, gui)
	mk("UISizeConstraint", { MaxSize = Vector2.new(680, 56) }, hint)
	bar = mk("Frame", { BackgroundTransparency = 1, Size = UDim2.fromOffset(if touchOnly then 372 else 280, 54), Position = if touchOnly then UDim2.new(0.5, -186, 1, -140) else UDim2.new(0.5, -140, 1, -150), Visible = false }, gui)
	local function btn(name, text, x, col)
		local b = mk("TextButton", { Name = name, Text = text, Font = Util.FONT, TextSize = 20, TextColor3 = C.ink, BackgroundColor3 = col, Size = UDim2.fromOffset(if touchOnly then 112 else 130, if touchOnly then 52 else 48), Position = UDim2.fromOffset(x, 3), BorderSizePixel = 0 }, bar)
		mk("UIStroke", { Color = C.ink, Thickness = 2 }, b)
		return b
	end
	btn("Confirm", "Place", 0, C.leaf).Activated:Connect(function()
		if pending then confirm(pending.x, pending.y) end
	end)
	local keepB = btn("Keep", "Keep: off", 252, C.creamD)
	keepB.Visible = false
	keepB.Activated:Connect(function()
		if mode and mode.kind == "place" then mode.multi = not mode.multi; keepOn = mode.multi; Audio.play("click"); updateGhost() end
	end)
	btn("Cancel", "Cancel", 150, C.creamD).Activated:Connect(function()
		-- in edit mode with nothing being moved, this button is "Done" and must leave edit mode
		if editMode and not mode then Controller.toggleEdit() else Controller.cancel() end
	end)

	popup = mk("Frame", { BackgroundColor3 = C.wood, Size = UDim2.fromOffset(180, 92), Visible = false, BorderSizePixel = 0, Active = true }, gui)
	mk("UIStroke", { Color = C.ink, Thickness = 2 }, popup)
	mk("TextLabel", { Name = "Title", BackgroundTransparency = 1, Size = UDim2.fromOffset(170, 20), Position = UDim2.fromOffset(5, 3), Font = Util.FONT, TextSize = 18, TextColor3 = C.cream, TextXAlignment = Enum.TextXAlignment.Left }, popup)
	mk("TextLabel", { Name = "Blurb", BackgroundTransparency = 1, Size = UDim2.fromOffset(170, 24), Position = UDim2.fromOffset(5, 22), Font = Util.FONT, TextSize = 12, TextColor3 = C.creamD, TextWrapped = true, TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Top }, popup)
	local mv = mk("TextButton", { Name = "Move", Text = "Move", Font = Util.FONT, TextSize = 16, TextColor3 = C.ink, BackgroundColor3 = C.cream, Size = UDim2.fromOffset(60, 28), Position = UDim2.fromOffset(5, 58), BorderSizePixel = 0 }, popup)
	local rm = mk("TextButton", { Name = "RemoveBtn", Text = "Remove", Font = Util.FONT, TextSize = 14, TextColor3 = C.ink, BackgroundColor3 = Color3.fromRGB(230, 150, 130), Size = UDim2.fromOffset(106, 28), Position = UDim2.fromOffset(69, 58), BorderSizePixel = 0 }, popup)
	if touchOnly then
		popup.Size = UDim2.fromOffset(210, 112)
		mv.Size = UDim2.fromOffset(84, 42); mv.Position = UDim2.fromOffset(5, 64); mv.TextSize = 20
		rm.Size = UDim2.fromOffset(112, 42); rm.Position = UDim2.fromOffset(93, 64); rm.TextSize = 16
	end
	mv.Activated:Connect(function()
		if popupItem then local r = popupItem; Controller.begin("move", r.t, r.id) end
	end)
	rm.Activated:Connect(function()
		if popupItem then act("remove", popupItem.id); Audio.play("pickup"); closePopup() end
	end)

	warnFrame = mk("Frame", { BackgroundColor3 = C.wood, Size = UDim2.fromOffset(400, 176), Position = UDim2.new(0.5, -200, 0.5, -88), Visible = false, BorderSizePixel = 0, Active = true, ZIndex = 20 }, gui)
	mk("UIStroke", { Color = C.ink, Thickness = 3 }, warnFrame)
	mk("TextLabel", { BackgroundTransparency = 1, Size = UDim2.fromOffset(380, 30), Position = UDim2.fromOffset(10, 8), Font = Util.FONT, TextSize = 24, TextColor3 = Color3.fromRGB(255, 200, 90), Text = "Careful!", ZIndex = 21 }, warnFrame)
	warnBody = mk("TextLabel", { BackgroundTransparency = 1, Size = UDim2.fromOffset(380, 66), Position = UDim2.fromOffset(10, 42), Font = Util.FONT, TextSize = 17, TextColor3 = C.cream, TextWrapped = true, ZIndex = 21 }, warnFrame)
	warnYes = mk("TextButton", { Text = "Dig anyway", Font = Util.FONT, TextSize = 20, TextColor3 = C.ink, BackgroundColor3 = Color3.fromRGB(230, 150, 130), Size = UDim2.fromOffset(180, 44), Position = UDim2.fromOffset(14, 118), BorderSizePixel = 0, ZIndex = 21 }, warnFrame)
	local warnNo = mk("TextButton", { Text = "Keep my fences", Font = Util.FONT, TextSize = 20, TextColor3 = C.ink, BackgroundColor3 = C.leaf, Size = UDim2.fromOffset(180, 44), Position = UDim2.fromOffset(206, 118), BorderSizePixel = 0, ZIndex = 21 }, warnFrame)
	warnYes.Activated:Connect(function()
		warnFrame.Visible = false
		Audio.play("click")
		local f = warnYes.onYes
		if f then f() end
	end)
	warnNo.Activated:Connect(function() warnFrame.Visible = false; Audio.play("click") end)

	local catcher = mk("TextButton", { Name = "Catcher", Text = "", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), ZIndex = 0, AutoButtonColor = false }, World.gui)
	local GuiService = game:GetService("GuiService")
	local downPos, dragDist, dragging, pinching = nil, 0, false, false
	local rDown, rDist = false, 0
	local lastMouse = nil
	local PG = Players.LocalPlayer:WaitForChild("PlayerGui")
	local function overUI(x, y)
		local inset = GuiService:GetGuiInset()
		for _, o in PG:GetGuiObjectsAtPosition(x - inset.X, y - inset.Y) do
			if o.Visible and not o:IsDescendantOf(World.gui) and (o.BackgroundTransparency < 0.95 or o:IsA("TextButton") or o:IsA("ImageButton")) then
				local sg = o:FindFirstAncestorOfClass("ScreenGui")
				if sg and sg.Name ~= "PondLoading" then return true end
			end
		end
		return false
	end
	-- Cursor space: GuiObject.AbsolutePosition (what World.toWorld uses) is measured from just below the Roblox top bar,
	-- but UIS:GetMouseLocation() is measured from the top of the window. gp() converts the latter to the former.
	-- (overUI below wants the raw GetMouseLocation, so it keeps using that.)
	local function gp()
		return UIS:GetMouseLocation() - GuiService:GetGuiInset()
	end
	catcher.MouseMoved:Connect(function() local p = gp(); mx, my = p.X, p.Y; hoverUpdate() end)
	UIS.InputBegan:Connect(function(input, gpe)
		local t = input.UserInputType
		if t == Enum.UserInputType.MouseButton2 then
			local p = UIS:GetMouseLocation()
			if not overUI(p.X, p.Y) then rDown = true; rDist = 0 end
		elseif t == Enum.UserInputType.MouseButton1 then
			local p = UIS:GetMouseLocation()
			if not overUI(p.X, p.Y) then downPos = gp(); dragDist = 0; dragging = false end
		elseif t == Enum.UserInputType.Touch then
			local inset = GuiService:GetGuiInset()
			local raw = Vector2.new(input.Position.X + inset.X, input.Position.Y + inset.Y)
			-- input.Position already excludes the top bar, so it is already in AbsolutePosition space
			if not overUI(raw.X, raw.Y) then downPos = Vector2.new(input.Position.X, input.Position.Y); dragDist = 0; dragging = false end
		end
	end)
	UIS.InputChanged:Connect(function(input, gpe)
		local t = input.UserInputType
		if t == Enum.UserInputType.MouseWheel then
			local p = UIS:GetMouseLocation()
			if not overUI(p.X, p.Y) then local q = gp(); World.zoomStep(if input.Position.Z > 0 then 1 else -1, q.X, q.Y) end
		elseif t == Enum.UserInputType.MouseMovement or t == Enum.UserInputType.Touch then
			local d = input.Delta
			if t == Enum.UserInputType.MouseMovement then
				local mp = UIS:GetMouseLocation()
				if lastMouse then d = mp - lastMouse end
				lastMouse = mp
			end
			if rDown and t == Enum.UserInputType.MouseMovement then
				rDist += math.abs(d.X) + math.abs(d.Y)
				World.panBy(d.X, d.Y)
			elseif downPos and not pinching then
				dragDist += math.abs(d.X) + math.abs(d.Y)
				if dragDist > 8 then dragging = true end
				if dragging then World.panBy(d.X, d.Y) end
			end
		end
	end)
	UIS.InputEnded:Connect(function(input, gp)
		local t = input.UserInputType
		if t == Enum.UserInputType.MouseButton2 then
			if rDown and rDist < 6 then Controller.back() end
			rDown = false
		elseif t == Enum.UserInputType.MouseButton1 or t == Enum.UserInputType.Touch then
			if downPos and not dragging and not pinching then press(downPos.X, downPos.Y) end
			downPos = nil; dragging = false
		end
	end)
	UIS.TouchPinch:Connect(function(positions, scale, velocity, state, gp)
		if gp then return end
		if state == Enum.UserInputState.Begin then pinching = true; Controller._lastPinch = 1; dragging = true
		elseif state == Enum.UserInputState.Change then
			local last = Controller._lastPinch or 1
			local cx, cy = 0, 0
			for _, p in positions do cx += p.X; cy += p.Y end
			World.zoomPinch(scale / last, cx / #positions, cy / #positions)
			Controller._lastPinch = scale
		else task.delay(0.2, function() pinching = false end) end
	end)
	UIS.InputBegan:Connect(function(input, gp)
		if input.KeyCode == Enum.KeyCode.Escape or input.KeyCode == Enum.KeyCode.Q then
			Controller.back()
		end
	end)
	game:GetService("RunService").RenderStepped:Connect(function(dt)
		if not UIS:GetFocusedTextBox() then
			local dx = (if UIS:IsKeyDown(Enum.KeyCode.A) or UIS:IsKeyDown(Enum.KeyCode.Left) then 1 else 0) - (if UIS:IsKeyDown(Enum.KeyCode.D) or UIS:IsKeyDown(Enum.KeyCode.Right) then 1 else 0)
			local dy = (if UIS:IsKeyDown(Enum.KeyCode.W) or UIS:IsKeyDown(Enum.KeyCode.Up) then 1 else 0) - (if UIS:IsKeyDown(Enum.KeyCode.S) or UIS:IsKeyDown(Enum.KeyCode.Down) then 1 else 0)
			if dx ~= 0 or dy ~= 0 then World.panBy(dx * 480 * dt, dy * 480 * dt) end
		end
		if mode and not touchOnly then updateGhost() end
		if popupItem and not World.items[popupItem.id] then closePopup() end
		if editMode then
			local k = 0.75 + 0.25 * math.sin(os.clock() * 5)
			for _, rec in World.items do if rec.label then rec.label.ImageColor3 = Color3.new(1, 1, k) end end
		end
	end)
end

return Controller
