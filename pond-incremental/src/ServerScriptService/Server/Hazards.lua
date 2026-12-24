--!strict
-- Fishermen: they walk to the shore, cast, and steal fish. Defenses drain their patience until they leave.
local RS = game:GetService("ReplicatedStorage")
local Config = require(RS.Shared.Config)
local Rules = require(RS.Shared.Rules)
local Geo = require(RS.Shared.Geo)

local Hazards = {}
local rng = Random.new()

local function defenderDrain(S: any, x: number, y: number): number
	local drain = 0
	for _, it in S.items do
		local def = Config.ITEMS[it.t]
		if def.scare then
			local dx, dy = x - it.x, y - it.y
			if dx * dx + dy * dy <= def.scare.radius ^ 2 then drain += def.scare.drain end
		end
	end
	return drain
end

local function fenceBlocked(S: any, x: number, y: number): boolean
	for _, it in S.items do
		local def = Config.ITEMS[it.t]
		if def.block then
			local dx, dy = x - it.x, y - it.y
			if dx * dx + dy * dy <= def.block ^ 2 then return true end
		end
	end
	return false
end

local function pickSpot(S: any): (number?, number?)
	local bestX, bestY, bestDrain = nil, nil, 1e9
	for _ = 1, 10 do
		local d = S.discs[rng:NextInteger(1, #S.discs)]
		local a = rng:NextNumber() * math.pi * 2
		local px, py = d.x + math.cos(a) * (d.r + 5), d.y + math.sin(a) * (d.r + 5)
		if Geo.inland(px, py, 4) and Geo.field(S.discs, px, py) < -3 and not fenceBlocked(S, px, py) then
			local hp = S.hallPos
			local nearHall = false
			if not nearHall then
				local dr = defenderDrain(S, px, py)
				if not bestX or (dr < bestDrain and rng:NextNumber() < 0.65) then bestX, bestY, bestDrain = px, py, dr end
			end
		end
	end
	return bestX, bestY
end

local function pickType(hall: number): string
	local total = 0
	for id, def in Config.FISHERMEN do total += def.weight[hall] end
	local r = rng:NextNumber() * total
	for _, id in Config.FISHERMAN_ORDER do
		r -= Config.FISHERMEN[id].weight[hall]
		if r <= 0 and Config.FISHERMEN[id].weight[hall] > 0 then return id end
	end
	return "boy"
end

local function spawn(P: any, typeId: string, harmless: boolean?)
	local S = P.S
	local def = Config.FISHERMEN[typeId]
	local sx, sy = pickSpot(S)
	local a = rng:NextNumber() * math.pi * 2
	local ex, ey = 512 + math.cos(a) * 300, 512 + math.sin(a) * 300
	S.fmId += 1
	local pat = def.patience * (1 + 0.08 * (S.hall - 1))
	local f = {
		id = S.fmId, t = typeId, x = ex, y = ey, tx = sx or 512, ty = sy or 512, state = if sx then "walk" else "lost",
		patience = pat, maxP = pat, timer = def.interval * 0.7, stay = def.interval * 5, speed = def.speed,
		catches = 0, harmless = harmless == true, t2 = 0,
	}
	if not sx then f.state = "flee"; f.t2 = 12 end -- nowhere to cast: wanders off
	S.fm[f.id] = f
	P.send("fm", { id = f.id, t = typeId, x = ex, y = ey, tx = f.tx, ty = f.ty, speed = def.speed, p = 1, flee = f.state == "flee", harmless = f.harmless })
	if not sx then P.toast("A fisherman found nowhere to cast and gave up.") end
end

local function scare(P: any, f: any)
	local S = P.S
	local def = Config.FISHERMEN[f.t]
	f.state = "flee"; f.t2 = 11
	local reward = def.bounty * (1 + 0.2 * S.hall)
	if f.harmless then reward = 60 end
	S.crumbs += reward; S.total += reward
	S.repelled += 1
	local pearl = 0
	if not f.harmless and rng:NextNumber() < 0.25 then pearl = 1; S.pearls += 1 end
	P.send("fmf", { id = f.id, scared = true, reward = reward, pearl = pearl })
	P.chron(("The keeper chased off a %s."):format(string.lower(def.name)))
end

local function leave(P: any, f: any)
	f.state = "flee"; f.t2 = 11
	P.send("fmf", { id = f.id, scared = false })
end

local function attempt(P: any, f: any)
	local S = P.S
	local def = Config.FISHERMEN[f.t]
	if f.harmless then P.send("fmc", { id = f.id, n = 0, why = "tutorial" }); return end
	if Rules.active(S, "mist") then P.send("fmc", { id = f.id, n = 0, why = "mist" }); return end
	local total = Rules.fishTotal(S)
	if total <= 0 then return end
	local prot = 0
	for _, it in S.items do
		local dx, dy = it.x - f.x, it.y - f.y
		local d2 = dx * dx + dy * dy
		if it.t == "reeds" and d2 < 30 ^ 2 then prot += 0.12
		elseif it.t == "lily" and d2 < 34 ^ 2 then prot += 0.06 end
	end
	prot = math.min(prot, 0.65)
	if rng:NextNumber() < prot then P.send("fmc", { id = f.id, n = 0, why = "reeds" }); return end
	local pick = rng:NextNumber() * total
	local sp = nil
	for id, n in S.fish do
		pick -= n
		if pick <= 0 then sp = id; break end
	end
	if not sp then return end
	local n = math.min(def.steal, S.fish[sp])
	S.fish[sp] -= n
	if S.fish[sp] <= 0 then S.fish[sp] = nil end
	f.catches += 1
	P.send("fmc", { id = f.id, sp = sp, n = n })
	P.send("fish", S.fish)
	P.chron(("A %s hooked %d %s."):format(string.lower(def.name), n, string.lower(Config.FISH[sp].name)))
	if f.catches >= 3 then leave(P, f) end
end

function Hazards.init(P: any)
	local S = P.S
	S.fm = {}
	S.fmId = 0
	S.fmNext = S.clock + 100
end

function Hazards.update(P: any, dt: number)
	local S = P.S
	if not S.hallPos then return end
	-- scheduling
	if S.hall == 1 then
		if not S.flags.tutorialFisher and Rules.fishTotal(S) >= 2 and S.clock > Config.START_CLOCK + 150 then
			S.flags.tutorialFisher = true
			spawn(P, "boy", true)
			P.toast("A boy with a stick! Tap him to shoo him away.")
		end
	elseif S.clock >= S.fmNext then
		local active = 0
		for _ in S.fm do active += 1 end
		if active < S.hall + 1 then
			local t = pickType(S.hall)
			spawn(P, t, false)
			if S.hall >= 4 and rng:NextNumber() < 0.3 then spawn(P, t, false) end
			if t == "crew" then spawn(P, "netter", false) end
			P.toast("Fishermen spotted! Tap them to shoo them off.")
			S.fmNext = S.clock + math.max(45, 125 - 11 * S.hall + rng:NextNumber() * 40)
		else
			S.fmNext = S.clock + 15
		end
	end
	-- simulation
	P.fmAcc = (P.fmAcc or 0) + dt
	local sendP = false
	if P.fmAcc >= 0.5 then P.fmAcc = 0; sendP = true end
	for id, f in S.fm do
		if f.state == "flee" then
			f.t2 -= dt
			if f.t2 <= 0 then S.fm[id] = nil; P.send("fmx", { id = id }) end
		else
			local drain = defenderDrain(S, f.x, f.y) * (if Rules.active(S, "mist") then 2 else 1)
			if drain > 0 then f.patience -= drain * dt end
			if f.patience <= 0 then
				scare(P, f)
			elseif f.state == "walk" then
				local dx, dy = f.tx - f.x, f.ty - f.y
				local d = math.sqrt(dx * dx + dy * dy)
				local step = f.speed * dt
				if d <= step then
					f.x, f.y = f.tx, f.ty
					f.state = "fish"
					P.send("fms", { id = id, s = "fish" })
				else
					f.x += dx / d * step; f.y += dy / d * step
				end
			elseif f.state == "fish" then
				f.stay -= dt
				f.timer -= dt
				if f.timer <= 0 then
					f.timer = Config.FISHERMEN[f.t].interval * (0.85 + rng:NextNumber() * 0.3)
					attempt(P, f)
				end
				if f.stay <= 0 and f.state == "fish" then leave(P, f) end
			end
			if sendP and f.state ~= "flee" then P.send("fmp", { id = id, p = math.max(0, f.patience / f.maxP) }) end
		end
	end
end

function Hazards.shoo(P: any, id: number)
	local f = P.S.fm[id]
	if not f or f.state == "flee" then return end
	f.patience -= 4.5 + P.S.hall * 0.6
	if f.patience <= 0 then scare(P, f) else P.send("fmp", { id = id, p = f.patience / f.maxP, hit = true }) end
end

return Hazards
