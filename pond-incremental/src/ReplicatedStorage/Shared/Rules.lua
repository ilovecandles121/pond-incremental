--!strict
-- Pure game rules shared by server (authoritative) and client (display / prediction).
local Config = require(script.Parent.Config)

local Rules = {}

function Rules.recount(S: any)
	local c = {}
	for _, it in S.items do c[it.t] = (c[it.t] or 0) + 1 end
	S.counts = c
end

function Rules.count(S: any, id: string): number
	return (S.counts and S.counts[id]) or 0
end

function Rules.fishTotal(S: any): number
	local n = 0
	for _, v in S.fish do n += v end
	return n
end

function Rules.expansions(S: any): number
	local n = 0
	for _, d in S.discs do if not d.free then n += 1 end end
	return n - 1
end

function Rules.roomMax(S: any): number
	return 3 + 4 * Rules.expansions(S) + 2 * Rules.count(S, "lily")
end

function Rules.roomUsed(S: any): number
	local n = 0
	for id, v in S.fish do n += v * Config.FISH[id].room end
	return n
end

function Rules.phase(clock: number): number
	return (clock / Config.DAY) % 1
end

function Rules.nightK(clock: number): number
	local p = Rules.phase(clock)
	if p < 0.66 then return 0 end
	if p < 0.76 then return (p - 0.66) / 0.10 end
	if p < 0.94 then return 1 end
	return 1 - (p - 0.94) / 0.06
end

function Rules.tint(clock: number): (number, number, number, number)
	local p = Rules.phase(clock)
	local K = Config.TINT
	for i = 2, #K do
		if p <= K[i][1] then
			local a, b = K[i - 1], K[i]
			local t = (p - a[1]) / (b[1] - a[1])
			return a[2] + (b[2] - a[2]) * t, a[3] + (b[3] - a[3]) * t, a[4] + (b[4] - a[4]) * t, a[5] + (b[5] - a[5]) * t
		end
	end
	return 255, 255, 255, 0
end

function Rules.active(S: any, power: string): boolean
	local u = S.active and S.active[power]
	return u ~= nil and u > S.clock
end

function Rules.boostOn(S: any): boolean
	return (S.boostUntil or 0) > S.clock
end

function Rules.charm(S: any): number
	local c = 0
	for id, def in Config.ITEMS do
		if def.charm then c += def.charm * Rules.count(S, id) end
	end
	return math.min(c, 0.45)
end

function Rules.clubLevel(S: any): number
	if not S.club then return 0 end
	local n = 0
	for _, t in Config.CLUB_STEPS do if (S.total or 0) >= t then n += 1 end end
	return n
end

function Rules.offlineCap(S: any): number
	return Config.OFFLINE_CAP * (if S.passes and S.passes.stores then 4 else 1)
end

function Rules.offlineRate(S: any): number
	return Config.OFFLINE_RATE * (if S.passes and S.passes.offline then 2 else 1) * (if S.club == "dragon" then 1 + 0.08 * Rules.clubLevel(S) else 1)
end

function Rules.multiplier(S: any): number
	local nk = Rules.nightK(S.clock)
	local m = (1 + 0.10 * Rules.count(S, "reeds")) * (1 + 0.15 * Rules.count(S, "frog")) * (1 + Rules.charm(S))
	m *= 1 + 0.08 * Rules.count(S, "lantern") * nk
	if Rules.boostOn(S) then m *= 2 end
	if S.passes and S.passes.pond2 then m *= 2 end
	if S.passes and S.passes.bundle then m *= 1 + Config.BUNDLE.foodBonus end
	m *= 1 + 0.02 * Rules.clubLevel(S)
	m *= S.guildMul or 1 -- guild bonus: +1% per member (set by the server, mirrored to the client)
	if S.club == "frog" then m *= 1 + 0.06 * Rules.clubLevel(S) * nk end
	return m
end

function Rules.fishRate(S: any): number
	local r = 0
	for id, v in S.fish do r += v * Config.FISH[id].rate end
	return r
end

function Rules.rate(S: any): number
	local m = Rules.multiplier(S)
	if Rules.active(S, "rain") then m *= 1.6 end
	if S.club == "koi" then m *= 1 + 0.04 * Rules.clubLevel(S) end
	return Rules.fishRate(S) * m
end

function Rules.tapBase(level: number): number
	return 1 + level
end

function Rules.tapValue(S: any): number
	local v = Rules.tapBase(S.bread) * Rules.multiplier(S)
	if S.club == "lily" then v *= 1 + 0.04 * Rules.clubLevel(S) end
	if Rules.active(S, "frenzy") then v *= 3 end
	return v
end

function Rules.breadCost(level: number): number
	return math.ceil(12 * 1.38 ^ level)
end

function Rules.fishCost(id: string, owned: number): number
	local d = Config.FISH[id]
	return math.ceil(d.base * d.growth ^ owned)
end

function Rules.itemCost(id: string, owned: number): number
	local d = Config.ITEMS[id]
	return math.ceil(d.base * d.growth ^ owned)
end

function Rules.expandCost(n: number): number
	return math.ceil(75 * 3.4 ^ (n - 1))
end

function Rules.expandRadius(n: number): number
	return 16 + 2 * n
end

function Rules.hallCost(level: number): number
	return Config.HALL[level].cost
end

function Rules.itemMax(S: any, id: string): number
	if id == "lily" then return math.min(Config.ITEMS.lily.max, Config.HALL[S.hall].lily) end
	return Config.ITEMS[id].max
end

function Rules.stats(S: any): { [string]: number }
	local st = {
		taps = S.taps, fish = Rules.fishTotal(S), expansions = Rules.expansions(S), hall = S.hall, repelled = S.repelled,
		carp = S.fish.carp or 0, koi = S.fish.koi or 0,
	}
	for id in Config.ITEMS do st[id] = Rules.count(S, id) end
	return st
end

function Rules.goalDone(S: any, idx: number): boolean
	local g = Config.GOALS[idx]
	if not g then return false end
	return (Rules.stats(S)[g.stat] or 0) >= g.target
end

return Rules
