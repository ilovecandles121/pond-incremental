--!strict
-- Authoritative game logic for one player's pond. The client only ever requests; this validates and decides.
local RS = game:GetService("ReplicatedStorage")
local Config = require(RS.Shared.Config)
local Rules = require(RS.Shared.Rules)
local Geo = require(RS.Shared.Geo)
local Hazards = require(script.Parent.Hazards)
local Guilds = require(script.Parent.Guilds)
local MarketplaceService = game:GetService("MarketplaceService")
local sessions: { [Player]: any } = {}

local Game = {}

local function newState(): any
	return {
		crumbs = 0, total = 0, pearls = 0, taps = 0, repelled = 0,
		hall = 1, hallPos = { x = 512, y = 512 },
		-- an uneven starter pond: one main disc plus free lobes (free discs do not count as dug expansions)
		discs = {
			{ x = Config.START_DISC.x, y = Config.START_DISC.y, r = Config.START_DISC.r - 4 },
			{ x = Config.START_DISC.x + 11, y = Config.START_DISC.y + 7, r = 11, free = true },
			{ x = Config.START_DISC.x - 12, y = Config.START_DISC.y + 9, r = 9, free = true },
			{ x = Config.START_DISC.x + 3, y = Config.START_DISC.y - 12, r = 8, free = true },
		},
		items = {}, nextUid = 1, fish = {}, bread = 0, goal = 1,
		clock = Config.START_CLOCK, boostUntil = 0, boostReady = 0, active = {}, cd = {},
		daily = { last = 0, streak = 0 }, chron = {}, flags = {}, sfx = true, music = true,
		fm = {}, fmId = 0, fmNext = 148, counts = {},
	}
end

function Game.serialize(S: any): any
	local items = {}
	for _, it in S.items do table.insert(items, { t = it.t, x = it.x, y = it.y, v = it.v }) end
	local discs = {}
	for _, d in S.discs do table.insert(discs, { x = d.x, y = d.y, r = d.r, free = d.free }) end
	local chron = {}
	for i = 1, math.min(#S.chron, 40) do table.insert(chron, S.chron[i]) end
	local fish = {}
	for k, v in S.fish do fish[k] = v end
	return {
		crumbs = S.crumbs, total = S.total, pearls = S.pearls, taps = S.taps, repelled = S.repelled,
		hall = S.hall, hallPos = S.hallPos, discs = discs, items = items, fish = fish, bread = S.bread, goal = S.goal,
		clock = S.clock, boostUntil = S.boostUntil, boostReady = S.boostReady, daily = S.daily, chron = chron,
		flags = S.flags, sfx = S.sfx, music = S.music, savedAt = os.time(), club = S.club, guildId = S.guildId,
	}
end

local function numOr(v: any, d: number): number
	return if typeof(v) == "number" and v == v and math.abs(v) < 1e15 then v else d
end

function Game.deserialize(data: any): any
	local S = newState()
	if typeof(data) ~= "table" then return S end
	S.crumbs = numOr(data.crumbs, 0); S.total = numOr(data.total, 0); S.pearls = numOr(data.pearls, 0)
	S.taps = numOr(data.taps, 0); S.repelled = numOr(data.repelled, 0)
	S.hall = math.clamp(math.floor(numOr(data.hall, 1)), 1, #Config.HALL)
	S.hallPos = { x = 512, y = 512 }
	if typeof(data.discs) == "table" and #data.discs > 0 then
		S.discs = {}
		for _, d in data.discs do table.insert(S.discs, { x = numOr(d.x, 512), y = numOr(d.y, 512), r = numOr(d.r, 20), free = if d.free == true then true else nil }) end
	end
	if typeof(data.items) == "table" then
		for _, it in data.items do
			if Config.ITEMS[it.t] then
				local uid = S.nextUid; S.nextUid += 1
				S.items[uid] = { t = it.t, x = numOr(it.x, 512), y = numOr(it.y, 512), v = math.floor(numOr(it.v, 0)) }
			end
		end
	end
	if typeof(data.fish) == "table" then
		for id, n in data.fish do if Config.FISH[id] and numOr(n, 0) > 0 then S.fish[id] = math.floor(n) end end
	end
	S.bread = math.clamp(math.floor(numOr(data.bread, 0)), 0, 60)
	S.goal = math.clamp(math.floor(numOr(data.goal, 1)), 1, #Config.GOALS + 1)
	S.clock = numOr(data.clock, Config.START_CLOCK)
	S.boostUntil = numOr(data.boostUntil, 0); S.boostReady = numOr(data.boostReady, 0)
	if typeof(data.daily) == "table" then S.daily = { last = numOr(data.daily.last, 0), streak = numOr(data.daily.streak, 0) } end
	if typeof(data.chron) == "table" then S.chron = data.chron end
	if typeof(data.flags) == "table" then S.flags = data.flags end
	S.sfx = data.sfx ~= false; S.music = data.music ~= false
	for _, c in Config.CLUBS do if c.id == data.club then S.club = c.id end end
	if typeof(data.guildId) == "string" and #data.guildId <= 20 then S.guildId = data.guildId end
	S.savedAt = numOr(data.savedAt, os.time())
	return S
end

local function ownsPass(player: Player, id: number): boolean
	if id <= 0 then return false end
	local ok, owned = pcall(function() return MarketplaceService:UserOwnsGamePassAsync(player.UserId, id) end)
	return ok and owned == true
end

-- the bundle includes every pass
local function grantBundle(S: any)
	for _, ps in Config.PASSES do S.passes[ps.key] = true end
	S.passes[Config.BUNDLE.key] = true
end

-- One "session" per player: P = { player, S, send, toast, chron, ... }
function Game.new(player: Player, remote: RemoteEvent, data: any): any
	local S = Game.deserialize(data)
	Rules.recount(S)
	local P: any = { player = player, S = S, resT = 0, bucket = { t = 40, last = os.clock() } }
	P.send = function(kind: string, payload: any) remote:FireClient(player, kind, payload) end
	P.toast = function(text: string) P.send("toast", text) end
	P.chron = function(text: string)
		local entry = { d = math.floor(S.clock / Config.DAY) + 1, t = text }
		table.insert(S.chron, 1, entry)
		if #S.chron > 60 then table.remove(S.chron) end
		P.send("chron", entry)
	end
	Hazards.init(P)
	sessions[player] = P
	task.spawn(Guilds.sync, P) -- confirm the guild we were in is still ours, and learn its current size
	S.passes = {}
	for _, ps in Config.PASSES do
		if ownsPass(player, ps.id) then S.passes[ps.key] = true end
	end
	if ownsPass(player, Config.BUNDLE.id) then grantBundle(S) end
	if data == nil then
		P.firstTime = true
	else
		local away = math.max(0, os.time() - (S.savedAt or os.time()))
		if away > 60 then
			local earn = math.min(away, Rules.offlineCap(S)) * Rules.rate(S) * Rules.offlineRate(S)
			if earn >= 1 then
				S.crumbs += earn; S.total += earn
				P.welcome = { away = away, earned = earn, cap = Rules.offlineCap(S) }
			end
		end
	end
	return P
end

function Game.snapshot(P: any): any
	local S = P.S
	local items = {}
	for uid, it in S.items do table.insert(items, { id = uid, t = it.t, x = it.x, y = it.y, v = it.v }) end
	local fm = {}
	for id, f in S.fm do
		table.insert(fm, { id = id, t = f.t, x = f.x, y = f.y, tx = f.tx, ty = f.ty, speed = f.speed, s = f.state, p = f.patience / f.maxP })
	end
	return {
		crumbs = S.crumbs, total = S.total, pearls = S.pearls, taps = S.taps, repelled = S.repelled,
		hall = S.hall, hallPos = S.hallPos, discs = S.discs, items = items, fish = S.fish, bread = S.bread, goal = S.goal,
		clock = S.clock, boostUntil = S.boostUntil, boostReady = S.boostReady, active = S.active, cd = S.cd,
		daily = S.daily, today = math.floor(os.time() / 86400), chron = S.chron, sfx = S.sfx, music = S.music, fm = fm,
		welcome = P.welcome, firstTime = P.firstTime, club = S.club, passes = S.passes, dealDay = S.flags.dealDay, starter = S.flags.starter == true,
		guild = P.guildView, guildMul = S.guildMul,
	}
end

-- ---------- validation helpers ----------
local function num(v: any, lo: number, hi: number): number?
	if typeof(v) ~= "number" or v ~= v or v < lo or v > hi then return nil end
	return v
end

local function itemOverlap(S: any, def: any, x: number, y: number, ignore: number?): boolean
	for uid, it in S.items do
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

local function validPlacement(S: any, id: string, x: number, y: number, ignore: number?): (boolean, string?)
	local def = Config.ITEMS[id]
	if not Geo.inland(x, y, 8) then return false, "That is out at sea." end
	local d = Geo.dist(S.discs, x, y)
	if def.where == "water" then
		if d > -9 then return false, "Lily pads float on open water." end
	elseif def.where == "shore" then
		if d < -3 or d > 14 then return false, "This one belongs right at the water's edge." end
	else
		if d < 11 then return false, "Too close to the water. Try the meadow." end
	end
	if itemOverlap(S, def, x, y, ignore) then return false, "Something is already there." end
	return true, nil
end

local function validExpand(S: any, x: number, y: number, r: number): (boolean, string?)
	if not Geo.inland(x, y, r + 12) then return false, "That is out at sea." end
	local d = Geo.dist(S.discs, x, y)
	if d < -12 or d > 12 then return false, "Dig along the water's edge." end
	for _, it in S.items do
		local def = Config.ITEMS[it.t]
		if def.where ~= "water" and it.t ~= "fence" then
			local dx, dy = x - it.x, y - it.y
			local need = r - 1
			if dx * dx + dy * dy < need * need and Geo.field(S.discs, it.x, it.y) < 0 then return false, def.name .. " is in the way. Move it first." end
		end
	end
	return true, nil
end

local function rejected(P: any, msg: string?)
	P.send("deny", msg or "That did not work.")
end

-- ---------- actions ----------
local A: { [string]: (any, ...any) -> () } = {}

function A.tap(P: any, x: any, y: any)
	local S = P.S
	if not (num(x, 0, Config.WORLD) and num(y, 0, Config.WORLD)) then return end
	local v = Rules.tapValue(S)
	local bonus = if Rules.fishTotal(S) > 0 then v * 0.6 else 0
	S.crumbs += v + bonus; S.total += v + bonus
	S.taps += 1
end

function A.buyBread(P: any)
	local S = P.S
	if S.bread >= 60 then return end
	local c = Rules.breadCost(S.bread)
	if S.crumbs < c then return end
	S.crumbs -= c; S.bread += 1
	P.send("bread", S.bread)
	if S.bread == 1 then P.chron("Someone left bread crumbs by the water.") end
end

function A.buyFish(P: any, id: any)
	local S = P.S
	if typeof(id) ~= "string" then return end
	local def = Config.FISH[id]
	if not def or S.hall < def.hall then return end
	local c = Rules.fishCost(id, S.fish[id] or 0)
	if S.crumbs < c then return end
	if Rules.roomUsed(S) + def.room > Rules.roomMax(S) then rejected(P, "No room. Add lily pads or dig the pond wider."); return end
	S.crumbs -= c
	S.fish[id] = (S.fish[id] or 0) + 1
	P.send("fish", S.fish)
	P.send("fishnew", id)
	if Rules.fishTotal(S) == 1 then P.chron("The first fish arrived, small and silver.")
	elseif id == "carp" and S.fish.carp == 1 then P.chron("A heavy carp rolled in the shallows.")
	elseif id == "koi" and S.fish.koi == 1 then P.chron("A koi, orange as a lantern, rose from the deep.")
	elseif id == "moonkoi" and S.fish.moonkoi == 1 then P.chron("A moonkoi surfaced, and the water glowed.") end
end

function A.place(P: any, id: any, x: any, y: any, variant: any)
	local S = P.S
	if typeof(id) ~= "string" or not (num(x, 0, Config.WORLD) and num(y, 0, Config.WORLD)) then return end
	local def = Config.ITEMS[id]
	if not def or S.hall < def.hall then return end
	local n = Rules.count(S, id)
	if n >= Rules.itemMax(S, id) then rejected(P, "You have as many as the Hall allows."); return end
	local c = Rules.itemCost(id, n)
	if S.crumbs < c then rejected(P, "Not enough food yet."); return end
	local ok, why = validPlacement(S, id, x :: number, y :: number, nil)
	if not ok then rejected(P, why); return end
	S.crumbs -= c
	local uid = S.nextUid; S.nextUid += 1
	local v = if typeof(variant) == "number" then math.clamp(math.floor(variant), 0, 7) else 0
	S.items[uid] = { t = id, x = x, y = y, v = v }
	Rules.recount(S)
	P.send("item+", { id = uid, t = id, x = x, y = y, v = v })
	if n == 0 then
		if id == "lily" then P.chron("A lily pad unrolled on the water.")
		elseif id == "reeds" then P.chron("Reeds took root along the bank.")
		elseif id == "frog" then P.chron("A frog sang from the bank at dusk.")
		elseif id == "scarecrow" then P.chron("A scarecrow went up. The crows approved.")
		elseif id == "doghouse" then P.chron("A good dog took up watch by the water.")
		elseif id == "tower" then P.chron("A watchtower rose above the reeds.") end
	end
end

function A.move(P: any, uid: any, x: any, y: any)
	local S = P.S
	if typeof(uid) ~= "number" or not (num(x, 0, Config.WORLD) and num(y, 0, Config.WORLD)) then return end
	local it = S.items[uid]
	if not it then return end
	local ok, why = validPlacement(S, it.t, x :: number, y :: number, uid)
	if not ok then rejected(P, why); return end
	it.x = x; it.y = y
	P.send("item~", { id = uid, x = x, y = y })
end

function A.remove(P: any, uid: any)
	local S = P.S
	if typeof(uid) ~= "number" then return end
	local it = S.items[uid]
	if not it then return end
	local n = Rules.count(S, it.t)
	local refund = math.floor(Rules.itemCost(it.t, math.max(0, n - 1)) * 0.5)
	S.items[uid] = nil
	S.crumbs += refund
	Rules.recount(S)
	-- losing lily pads may put the pond over capacity: fish stay, but no new ones until there is room
	P.send("item-", { id = uid, refund = refund })
end

function A.expand(P: any, x: any, y: any)
	local S = P.S
	if not (num(x, 0, Config.WORLD) and num(y, 0, Config.WORLD)) then return end
	local n = Rules.expansions(S) + 1
	if n > Config.HALL[S.hall].expansions then rejected(P, "Grow the Hall to dig any wider."); return end
	local c = Rules.expandCost(n)
	if S.crumbs < c then rejected(P, "Not enough food yet."); return end
	local r = Rules.expandRadius(n)
	local ok, why = validExpand(S, x :: number, y :: number, r)
	if not ok then rejected(P, why); return end
	S.crumbs -= c
	local d = { x = x, y = y, r = r }
	table.insert(S.discs, d)
	P.send("disc+", d)
	-- fences inside the new bay are removed (half their cost comes back)
	local lost = 0
	local fneed = r + 3
	for uid, it in S.items do
		if it.t == "fence" then
			local fdx, fdy = it.x - (x :: number), it.y - (y :: number)
			if fdx * fdx + fdy * fdy < fneed * fneed then
				local fn = Rules.count(S, "fence")
				local refund = math.floor(Rules.itemCost("fence", math.max(0, fn - 1)) * 0.5)
				S.items[uid] = nil
				S.crumbs += refund
				Rules.recount(S)
				P.send("item-", { id = uid, refund = refund })
				lost += 1
			end
		end
	end
	if lost > 0 then P.toast(("The new bay removed %d fence(s). Place them again."):format(lost)) end
	if n == 1 then P.chron("The banks gave way, and the puddle became a pond.") end
end

function A.hallPlace(P: any, x: any, y: any)
	local S = P.S
	if S.hallPos or not (num(x, 0, Config.WORLD) and num(y, 0, Config.WORLD)) then return end
	local m = Config.EDGE_MARGIN + Config.HALL_RADIUS
	local hx, hy = x :: number, y :: number
	if not Geo.inland(hx, hy, Config.HALL_RADIUS + 10) then rejected(P, "That is out at sea."); return end
	if Geo.dist(S.discs, hx, hy) < Config.HALL_RADIUS + 18 then rejected(P, "Leave some room between the Hall and the water."); return end
	S.hallPos = { x = x, y = y }
	P.send("hall", { x = x, y = y, level = S.hall, first = true })
	P.chron("A hut of reeds went up beside a puddle.")
	S.fmNext = S.clock + 100
end

function A.hallUp(P: any)
	local S = P.S
	if not S.hallPos or S.hall >= #Config.HALL then return end
	local c = Rules.hallCost(S.hall + 1)
	if S.crumbs < c then return end
	S.crumbs -= c
	S.hall += 1
	-- the pond physically grows along its edges; shore and meadow items near the edge move out with it
	local grow = ({ 0, 14, 16, 18, 20, 22 })[S.hall] or 0
	local oldR, radii = {}, {}
	for i, d in S.discs do
		oldR[i] = d.r
		if grow > 0 and Geo.inland(d.x, d.y, d.r + grow + 14) then d.r += grow end
		radii[i] = d.r
	end
	local moved = {}
	for uid, it in S.items do
		if Config.ITEMS[it.t].where ~= "water" then
			local best, bd = nil, 1e9
			for i, d in S.discs do
				local dd = math.abs(math.sqrt((it.x - d.x) ^ 2 + (it.y - d.y) ^ 2) - oldR[i])
				if dd < bd then bd = dd; best = i end
			end
			if best and bd < 60 then
				local d = S.discs[best]
				local delta = d.r - oldR[best]
				local vx, vy = it.x - d.x, it.y - d.y
				local len = math.sqrt(vx * vx + vy * vy)
				if delta > 0 and len > 0.5 then
					local nx, ny = it.x + vx / len * delta, it.y + vy / len * delta
					if Geo.inland(nx, ny, 8) then it.x = nx; it.y = ny; moved[uid] = it end
				end
			end
		end
	end
	P.send("hall", { x = S.hallPos.x, y = S.hallPos.y, level = S.hall, radii = radii })
	-- one gentle thank-you nudge, only after the very first growth, never again
	if S.hall == 2 and not S.flags.nudged then
		S.flags.nudged = true
		task.delay(7, function() P.send("nudge") end)
	end
	for uid, it in moved do P.send("item~", { id = uid, x = it.x, y = it.y }) end
	P.chron(Config.HALL[S.hall].story)
end

function A.claimGoal(P: any)
	local S = P.S
	local g = Config.GOALS[S.goal]
	if not g or not Rules.goalDone(S, S.goal) then return end
	S.crumbs += g.reward; S.total += g.reward
	if g.pearls then S.pearls += g.pearls * (if S.passes.diver then 2 else 1) end
	S.goal += 1
	P.send("goal", { goal = S.goal, reward = g.reward, pearls = g.pearls })
end

function A.power(P: any, id: any)
	local S = P.S
	if typeof(id) ~= "string" then return end
	local def
	for _, p in Config.POWERS do if p.id == id then def = p end end
	if not def then return end
	if (S.cd[id] or 0) > S.clock then return end
	S.active[id] = S.clock + def.dur
	S.cd[id] = S.clock + def.cd
	P.send("power", { id = id, untilT = S.active[id], ready = S.cd[id] })
end

function A.boost(P: any)
	local S = P.S
	if S.boostReady > S.clock then return end
	S.boostUntil = S.clock + 60
	S.boostReady = S.clock + 240
	P.send("boost", { untilT = S.boostUntil, ready = S.boostReady })
end

function A.shoo(P: any, id: any)
	if typeof(id) ~= "number" then return end
	Hazards.shoo(P, id)
end

function A.daily(P: any)
	local S = P.S
	local day = math.floor(os.time() / 86400)
	if S.daily.last == day then return end
	local streak = if S.daily.last == day - 1 then S.daily.streak % 7 + 1 else 1
	local r = Config.DAILY[streak]
	local gotC, gotP = 0, 0
	if r.kind == "crumbs" then
		gotC = math.max(Rules.rate(S) * 60 * r.mins, 120 * streak)
		if r.pearls then gotP = r.pearls end
	elseif r.kind == "pearls" then gotP = r.amount
	elseif r.kind == "boost" then S.boostUntil = math.max(S.boostUntil, S.clock + r.mins * 60) end
	if S.passes.diver then gotP *= 2 end
	S.crumbs += gotC; S.total += gotC; S.pearls += gotP
	S.daily = { last = day, streak = streak }
	P.send("dailyok", { streak = streak, crumbs = gotC, pearls = gotP, boostUntil = S.boostUntil })
end

function A.club(P: any, id: any)
	if typeof(id) ~= "string" then return end
	local S = P.S
	for _, c in Config.CLUBS do
		if c.id == id then
			if S.club == id then return end
			-- your first club is free; switching to a different one costs food
			local cost = if S.club then Config.CLUB_SWITCH_COST else 0
			if S.crumbs < cost then
				rejected(P, ("Switching clubs costs %d food."):format(cost))
				P.send("club", S.club) -- put the client back on its real club
				return
			end
			S.crumbs -= cost
			S.club = id
			P.send("club", id)
			if cost > 0 then P.toast(("Switched clubs.  -%d food"):format(cost)) end
			P.chron("Joined the " .. c.name .. ".")
			return
		end
	end
end

-- ---------- guilds (the work happens in Server.Guilds; these just hand the request over) ----------
function A.guildInfo(P: any) task.spawn(Guilds.info, P) end
function A.guildList(P: any) task.spawn(Guilds.list, P) end
function A.guildCreate(P: any, name: any, pub: any) task.spawn(Guilds.create, P, name, pub) end
function A.guildJoin(P: any, key: any) task.spawn(Guilds.join, P, key) end
function A.guildLeave(P: any) task.spawn(Guilds.leave, P) end
function A.guildPublic(P: any, pub: any) task.spawn(Guilds.setPublic, P, pub) end

-- ------------------------------------------------------------ club tasks and visitors
local CQ_POOL = {
	{ stat = "taps", amts = { 60, 120, 240 }, text = "Tap the water %s times" },
	{ stat = "repelled", amts = { 1, 2, 3 }, text = "Chase off %s fishermen" },
	{ stat = "fish", amts = { 1, 2, 3 }, text = "Welcome %s new fish" },
	{ stat = "lily", amts = { 1, 2 }, text = "Float %s new lily pads" },
	{ stat = "total", food = true, text = "Earn %s food" },
}

local function cqShort(n: number): string
	if n >= 1e9 then return ("%.1fB"):format(n / 1e9) elseif n >= 1e6 then return ("%.1fM"):format(n / 1e6) elseif n >= 1e3 then return ("%.1fK"):format(n / 1e3) end
	return tostring(math.floor(n))
end

local function cqStat(S: any, stat: string): number
	if stat == "total" then return S.total end
	return Rules.stats(S)[stat] or 0
end

local function cqBuild(P: any)
	local S = P.S
	local day = math.floor(os.time() / 86400)
	local rng = Random.new(day * 17 + 3)
	local order = {}
	for i = 1, #CQ_POOL do order[i] = i end
	for i = #order, 2, -1 do local j = rng:NextInteger(1, i); order[i], order[j] = order[j], order[i] end
	local cq = { day = day, base = {}, tasks = {}, bonus = false }
	for _, idx in order do
		if #cq.tasks >= 3 then break end
		local d = CQ_POOL[idx]
		local amt
		if d.food then
			local x = math.max(Rules.rate(S) * 420, 800)
			local m = 10 ^ (math.floor(math.log10(x)) - 1)
			amt = math.floor(x / m) * m
		else
			amt = d.amts[rng:NextInteger(1, #d.amts)]
		end
		if not (d.stat == "lily" and Rules.count(S, "lily") >= Rules.itemMax(S, "lily")) then
			cq.base[d.stat] = cqStat(S, d.stat)
			table.insert(cq.tasks, { stat = d.stat, amount = amt, text = d.text:format(cqShort(amt)), claimed = false })
		end
	end
	S.flags.cq = cq
	return cq
end

local function cqEnsure(P: any)
	local S = P.S
	if not S.club then return nil end
	local cq = S.flags.cq
	if type(cq) ~= "table" or cq.day ~= math.floor(os.time() / 86400) or type(cq.tasks) ~= "table" or #cq.tasks == 0 or type(cq.base) ~= "table" then
		cq = cqBuild(P)
	end
	return cq
end

local function cqView(P: any)
	local S = P.S
	local cq = cqEnsure(P)
	if not cq then return nil end
	local L = Rules.clubLevel(S)
	local out = { tasks = {}, bonus = cq.bonus == true, greeted = S.flags.greeted or 0, reward = 2 + L // 2 }
	for _, t in cq.tasks do
		local p = math.clamp(cqStat(S, t.stat) - (cq.base[t.stat] or 0), 0, t.amount)
		table.insert(out.tasks, { text = t.text, progress = math.floor(p), goal = t.amount, claimed = t.claimed == true })
	end
	return out
end

local function cqPush(P: any)
	local v = cqView(P)
	if not v then return end
	local sig = {}
	for _, t in v.tasks do table.insert(sig, t.progress .. (if t.claimed then "c" else "")) end
	table.insert(sig, tostring(v.bonus)); table.insert(sig, tostring(v.greeted))
	local key = table.concat(sig, ",")
	if key == P.cqSig then return end
	P.cqSig = key
	P.send("cq", v)
end

function A.clubInfo(P: any)
	P.cqSig = nil
	cqPush(P)
end

function A.clubClaim(P: any, idx: any)
	local S = P.S
	if typeof(idx) ~= "number" or idx ~= math.floor(idx) or idx < 1 or idx > 3 then return end
	local cq = cqEnsure(P)
	if not cq then return end
	local t = cq.tasks[idx]
	if not t or t.claimed then return end
	if cqStat(S, t.stat) - (cq.base[t.stat] or 0) < t.amount then return end
	t.claimed = true
	local pearls = 2 + Rules.clubLevel(S) // 2
	if S.passes and S.passes.diver then pearls *= 2 end
	S.pearls += pearls
	P.toast(("Club task done!  +%d pearls"):format(pearls))
	local all = true
	for _, x in cq.tasks do if not x.claimed then all = false end end
	if all and not cq.bonus then
		cq.bonus = true
		local gain = math.max(Rules.rate(S) * 60 * 5, 300)
		S.crumbs += gain; S.total += gain; S.pearls += 5
		P.toast("Every club task done!  Bonus chest: +5 pearls and 5 minutes of food.")
		P.chron("Finished every club task for the day. The club left a little chest on the bank.")
	end
	P.cqSig = nil
	cqPush(P)
end

local function clubDef(S: any)
	for _, c in Config.CLUBS do if c.id == S.club then return c end end
	return nil
end

local function visitTick(P: any)
	local S = P.S
	if not S.club or S.taps < 20 then return end
	if P.vis and S.clock > P.vis.untilT then P.vis = nil end
	if not P.visNext then P.visNext = S.clock + 100 end
	if P.vis or S.clock < P.visNext then return end
	local def = clubDef(S)
	if not def or not def.friend then return end
	P.visNext = S.clock + 240 + math.random() * 180
	P.vis = { untilT = S.clock + 45 }
	P.send("visitor", { club = def.id, name = def.friend.name, line = def.friend.lines[math.random(1, #def.friend.lines)], dur = 45 })
end

function A.greet(P: any)
	local S = P.S
	if not P.vis or S.clock > P.vis.untilT then return end
	P.vis = nil
	local def = clubDef(S)
	if not def then return end
	local L = Rules.clubLevel(S)
	local gain = math.max(Rules.rate(S) * 90, 100) * (1 + 0.1 * L)
	local pearls = if L >= 3 then 2 else 1
	S.crumbs += gain; S.total += gain; S.pearls += pearls
	S.flags.greeted = (S.flags.greeted or 0) + 1
	P.send("visitorDone", { name = def.friend.name, reply = def.friend.replies[math.random(1, #def.friend.replies)], gain = gain, pearls = pearls })
	P.chron(def.friend.name .. " stopped by the pond and left a gift.")
	P.cqSig = nil
end

function A.shopBuy(P: any, id: any)
	local S = P.S
	if typeof(id) ~= "string" then return end
	for _, it in Config.SHOP do
		if it.id == id then
			if S.pearls < it.cost then rejected(P, "Not enough pearls."); return end
			S.pearls -= it.cost
			if it.kind == "food" then
				local gain = math.max(Rules.rate(S) * 60 * it.mins, 50 * it.mins)
				S.crumbs += gain; S.total += gain
				P.toast(("Bought %d minutes of food."):format(it.mins))
			else
				S.boostUntil = math.max(S.boostUntil, S.clock) + it.mins * 60
				P.send("boost", { untilT = S.boostUntil, ready = S.boostReady })
			end
			return
		end
	end
end

local function passDef(key: string): any
	if key == Config.BUNDLE.key then return Config.BUNDLE end
	for _, ps in Config.PASSES do if ps.key == key then return ps end end
	return nil
end

local function today(): number
	return math.floor(os.time() / 86400)
end

local function foodFor(S: any, mins: number): number
	return math.max(Rules.rate(S) * 60 * mins, 50 * mins)
end

function A.buyPass(P: any, key: any)
	if typeof(key) ~= "string" then return end
	local ps = passDef(key)
	if not ps then return end
	if P.S.passes[key] then P.toast("You already own this."); return end
	if ps.id <= 0 then P.toast("Not on sale yet. Coming soon!"); return end
	MarketplaceService:PromptGamePassPurchase(P.player, ps.id)
end

-- Developer products: the client only asks to see the prompt. Nothing is granted until the receipt arrives (see Game.grantProduct).
function A.buyProduct(P: any, key: any)
	if typeof(key) ~= "string" then return end
	for _, def in Config.PRODUCTS do
		if def.key == key then
			local S = P.S
			if def.id <= 0 then P.toast("Not on sale yet. Coming soon!"); return end
			if def.kind == "deal" and S.flags.dealDay == today() then P.toast("Today's deal is sold out. Back tomorrow!"); return end
			if def.kind == "starter" and S.flags.starter then P.toast("You already opened the Starter Pack."); return end
			MarketplaceService:PromptProductPurchase(P.player, def.id)
			return
		end
	end
end

function Game.productById(id: number): any
	for _, p in Config.PRODUCTS do if p.id > 0 and p.id == id then return p end end
	return nil
end

-- Called by the receipt handler in Main, once per real purchase. It never refuses: the Robux is already spent.
function Game.grantProduct(P: any, def: any)
	local S = P.S
	if def.kind == "pearls" then
		S.pearls += def.pearls
		P.toast(("+%d pearls. Thank you!"):format(def.pearls))
	elseif def.kind == "food" or def.kind == "deal" then
		local gain = foodFor(S, def.hours * 60)
		S.crumbs += gain; S.total += gain
		P.toast(("Bought %d hours of food."):format(def.hours))
		if def.kind == "deal" then S.flags.dealDay = today(); P.send("deal", S.flags.dealDay) end
	elseif def.kind == "starter" then
		local gain = foodFor(S, def.hours * 60)
		S.crumbs += gain; S.total += gain; S.pearls += def.pearls
		S.boostUntil = math.max(S.boostUntil, S.clock) + def.boostMins * 60
		S.flags.starter = true
		P.send("boost", { untilT = S.boostUntil, ready = S.boostReady })
		P.send("starter", true)
		P.toast("Starter Pack opened. Enjoy!")
	end
end

MarketplaceService.PromptGamePassPurchaseFinished:Connect(function(player: Player, passId: number, purchased: boolean)
	local P = sessions[player]
	if not P or not purchased then return end
	if Config.BUNDLE.id > 0 and passId == Config.BUNDLE.id then
		grantBundle(P.S)
		for key in P.S.passes do P.send("pass", key) end
		P.toast(Config.BUNDLE.name .. " unlocked!")
		return
	end
	for _, ps in Config.PASSES do
		if ps.id > 0 and ps.id == passId then
			P.S.passes[ps.key] = true
			P.send("pass", ps.key)
			P.toast(ps.name .. " unlocked!")
		end
	end
end)

-- Pass perks that run on the server: Heron Guard, Gift Basket, Pond Keeper. Called every 0.5 s from Game.update.
local function autos(P: any)
	local S = P.S
	local ps = S.passes
	P.autoN = (P.autoN or 0) + 1
	if ps.guard and P.autoN % 4 == 0 then
		for id, f in S.fm do
			if f.state ~= "flee" then Hazards.shoo(P, id) end
		end
	end
	if ps.autoclaim then
		if Config.GOALS[S.goal] and Rules.goalDone(S, S.goal) then A.claimGoal(P) end
		if S.daily.last ~= today() then A.daily(P) end
	end
	if ps.autobuy and P.autoN % 2 == 0 then
		local best, bestCost = nil, math.huge
		if S.bread < 60 then best = "bread"; bestCost = Rules.breadCost(S.bread) end
		for _, id in Config.FISH_ORDER do
			local def = Config.FISH[id]
			if S.hall >= def.hall and Rules.roomUsed(S) + def.room <= Rules.roomMax(S) then
				local c = Rules.fishCost(id, S.fish[id] or 0)
				if c < bestCost then best, bestCost = id, c end
			end
		end
		-- the keeper only spends what is comfortably spare: half of your food always stays yours
		if best and bestCost <= S.crumbs * 0.5 then
			if best == "bread" then A.buyBread(P) else A.buyFish(P, best) end
		end
	end
end

function A.setting(P: any, key: any, val: any)
	if typeof(val) ~= "boolean" then return end
	if key == "sfx" then P.S.sfx = val elseif key == "music" then P.S.music = val end
end

function Game.handle(P: any, action: any, ...: any)
	if typeof(action) ~= "string" then return end
	local now = os.clock()
	local b = P.bucket
	b.t = math.min(60, b.t + (now - b.last) * 40)
	b.last = now
	if b.t < 1 then return end
	b.t -= 1
	local fn = A[action]
	if fn then fn(P, ...) end
end

function Game.update(P: any, dt: number)
	local S = P.S
	S.clock += dt
	local r = Rules.rate(S)
	S.crumbs += r * dt
	S.total += r * dt
	Hazards.update(P, dt)
	P.autoT = (P.autoT or 0) + dt
	if P.autoT >= 0.5 then P.autoT = 0; autos(P) end
	local season = math.floor(S.clock / Config.DAY / 3) % 4 + 1
	if P.season and P.season ~= season then
		local lines = { "Spring came, and the banks turned green.", "Summer settled in. The water ran warm and bright.", "Autumn painted the trees, and the shallows went copper.", "Winter came. A thin skin of ice crept along the reeds." }
		P.chron(lines[season])
	end
	P.season = season
	-- the weather and the fish's moods change on their own now: rain, mist, a feeding frenzy, golden light
	if not P.evNext then P.evNext = S.clock + 120 end
	if S.clock >= P.evNext and S.taps >= 10 then
		P.evNext = S.clock + 150 + math.random() * 150
		local pick = math.random(1, 4)
		if pick == 4 then
			if S.boostUntil < S.clock then
				S.boostUntil = S.clock + 60
				P.send("boost", { untilT = S.boostUntil, ready = S.boostReady })
				P.toast("Golden light lies on the water. Food is doubled for a minute.")
				P.chron("Golden light lay on the water, and everything was worth double.")
			end
		else
			local def = Config.POWERS[pick]
			if def and (S.active[def.id] or 0) < S.clock then
				S.active[def.id] = S.clock + def.dur
				S.cd[def.id] = S.clock + def.dur
				P.send("power", { id = def.id, untilT = S.active[def.id], ready = S.cd[def.id] })
				local msgs = { frenzy = "The fish are stirring the surface. Tap fast!", mist = "Morning mist drifts over the pond.", rain = "A warm rain begins to fall. The fish are hungry." }
				P.toast(msgs[def.id] or def.desc)
				local logs = { frenzy = "The fish boiled up at the surface all at once.", mist = "A pale mist lay over the pond until the sun burned it off.", rain = "Warm rain pattered on the lily pads." }
				if logs[def.id] then P.chron(logs[def.id]) end
			end
		end
	end
	visitTick(P)
	P.guildT = (P.guildT or 0) + dt
	if P.guildT >= 150 then P.guildT = 0; if S.guildId then task.spawn(Guilds.sync, P) end end
	P.cqT = (P.cqT or 0) + dt
	if P.cqT >= 2 then P.cqT = 0; cqPush(P) end
	P.resT += dt
	if P.resT >= 0.25 then
		P.resT = 0
		P.send("res", { c = S.crumbs, p = S.pearls, t = S.total, clk = S.clock, taps = S.taps, rep = S.repelled })
	end
end

return Game
