--!strict
-- Guilds: player-made groups that live in their own DataStore, so every server sees the same ones.
-- When DataStore API access is off (Studio) it falls back to an in-memory table so the feature can still be tested.
local DataStoreService = game:GetService("DataStoreService")
local TextService = game:GetService("TextService")
local HttpService = game:GetService("HttpService")
local RS = game:GetService("ReplicatedStorage")
local Config = require(RS.Shared.Config)

local Guilds = {}
local CFG = Config.GUILD
local store = DataStoreService:GetDataStore("PondGuildsV1")
local mem: { [string]: any } = {}
local useMem = false

local CODE_LEN, ID_LEN = 6, 10
local CODE_CHARS = "ABCDEFGHJKMNPQRSTUVWXYZ23456789"

local function clone(v: any): any
	if typeof(v) ~= "table" then return v end
	local o = {}
	for k, x in v do o[k] = clone(x) end
	return o
end

local function studioOff(err: any): boolean
	local s = tostring(err):lower()
	return s:find("studioaccesstoapisnotallowed", 1, true) ~= nil or s:find("studio access to apis", 1, true) ~= nil or s:find("api access is not enabled", 1, true) ~= nil
end

-- atomic read-modify-write. fn(old) returns the new value, or nil to change nothing. Returns ok, newValue
local function update(key: string, fn: (any) -> any): (boolean, any)
	if not useMem then
		local result: any = nil
		local ok, err = pcall(function()
			store:UpdateAsync(key, function(old: any)
				result = fn(clone(old))
				return result
			end)
		end)
		if ok then return true, result end
		if studioOff(err) then useMem = true else return false, nil end
	end
	local new = fn(clone(mem[key]))
	if new ~= nil then mem[key] = new end
	return true, new
end

local function get(key: string): (boolean, any)
	if not useMem then
		local ok, v = pcall(function() return store:GetAsync(key) end)
		if ok then return true, v end
		if studioOff(v) then useMem = true else return false, nil end
	end
	return true, clone(mem[key])
end

local function remove(key: string)
	if not useMem then
		local ok, err = pcall(function() store:RemoveAsync(key) end)
		if ok then return end
		if studioOff(err) then useMem = true else return end
	end
	mem[key] = nil
end

local function count(t: any): number
	local n = 0
	for _ in t do n += 1 end
	return n
end

local function send(P: any, kind: string, payload: any)
	if P.player.Parent then P.send(kind, payload) end
end

local function view(rec: any, userId: number): any
	local members = {}
	for uid, name in rec.members do
		table.insert(members, { name = name, owner = tonumber(uid) == rec.owner })
	end
	table.sort(members, function(a, b)
		if a.owner ~= b.owner then return a.owner end
		return a.name < b.name
	end)
	local n = #members
	return {
		id = rec.id, name = rec.name, pub = rec.pub, mine = rec.owner == userId, code = rec.code,
		n = n, max = CFG.MAX_MEMBERS, mul = 1 + CFG.BONUS_PER_MEMBER * n, members = members,
	}
end

local function apply(P: any, rec: any)
	local S = P.S
	if rec then
		local v = view(rec, P.player.UserId)
		S.guildId = rec.id
		S.guildMul = v.mul
		P.guildView = v
		send(P, "guild", v)
	else
		S.guildId = nil; S.guildMul = nil; P.guildView = nil
		send(P, "guild", false)
	end
end

-- keep the public index (name, privacy, member count) in step with a guild's record
local function syncIdx(rec: any)
	update("idx", function(idx)
		if not idx then return nil end
		for i, e in idx.list do
			if e.id == rec.id then
				if rec.gone then table.remove(idx.list, i)
				else e.n = count(rec.members); e.pub = rec.pub; e.name = rec.name end
				return idx
			end
		end
		return nil
	end)
end

local function makeCode(): string
	return ("%06d"):format(math.random(0, 999999)) -- 6 digits, easy to type on any device
end

local function newId(): string
	local g = HttpService:GenerateGUID(false):gsub("%-", "")
	return g:sub(1, ID_LEN):upper()
end

-- One guild action at a time per player, so a double click cannot found two guilds or spend twice.
local function guarded(P: any, fn: () -> ())
	if P.guildBusy then return end
	P.guildBusy = true
	local ok, err = pcall(fn)
	P.guildBusy = false
	if not ok then warn("[Pond] guild action failed: " .. tostring(err)) end
end

function Guilds.sync(P: any)
	local S = P.S
	if not S.guildId then return end
	local ok, rec = get("g_" .. S.guildId)
	if not ok then return end -- keep what we have and try again later
	if rec and rec.members[tostring(P.player.UserId)] then
		apply(P, rec)
	else
		apply(P, nil)
		P.toast("You are no longer in your guild.")
	end
end

function Guilds.info(P: any)
	if P.S.guildId then Guilds.sync(P) else send(P, "guild", false) end
end

function Guilds.list(P: any)
	local ok, idx = get("idx")
	local out = {}
	if ok and idx then
		for _, e in idx.list do
			if e.pub then table.insert(out, { id = e.id, name = e.name, n = e.n, max = CFG.MAX_MEMBERS, code = e.code, mul = 1 + CFG.BONUS_PER_MEMBER * e.n }) end
		end
	end
	table.sort(out, function(a, b) if a.n ~= b.n then return a.n > b.n end return a.name < b.name end)
	while #out > 30 do table.remove(out) end
	send(P, "guildlist", out)
end

function Guilds.create(P: any, rawName: any, pub: any)
	if typeof(rawName) ~= "string" or typeof(pub) ~= "boolean" then return end
	guarded(P, function()
		local S = P.S
		local function fail(msg: string, refund: boolean?)
			if refund then S.crumbs += CFG.COST end
			send(P, "deny", msg)
		end
		if S.guildId then return fail("You are already in a guild.") end
		if S.crumbs < CFG.COST then return fail(("A guild costs %d food to found."):format(CFG.COST)) end
		local name = rawName:gsub("%s+", " "):match("^%s*(.-)%s*$") or ""
		if #name < CFG.NAME_MIN or #name > CFG.NAME_MAX then return fail(("Guild names are %d to %d characters."):format(CFG.NAME_MIN, CFG.NAME_MAX)) end
		if not name:match("^[%w '%-]+$") then return fail("Use only letters, numbers, spaces and dashes.") end
		-- names are player-written, so they go through Roblox's text filter
		local okF, filtered = pcall(function()
			return TextService:FilterStringAsync(name, P.player.UserId, Enum.TextFilterContext.PublicChat):GetNonChatStringForBroadcastAsync()
		end)
		if not okF then return fail("Could not check that name. Try again in a moment.") end
		if filtered ~= name then return fail("That name is not allowed.") end
		if S.crumbs < CFG.COST then return fail(("A guild costs %d food to found."):format(CFG.COST)) end
		S.crumbs -= CFG.COST -- paid up front; refunded on any failure below

		local uid = P.player.UserId
		local id = newId()
		-- every guild, public or private, gets its own unique 6 digit code; claim one before anything else
		local code: string? = nil
		for _ = 1, 8 do
			local c = makeCode()
			local okR, got = update("c_" .. c, function(old) if old then return nil end return { id = id } end)
			if not okR then return fail("Guilds are unavailable right now. Try again soon.", true) end
			if got ~= nil then code = c; break end
		end
		if not code then return fail("Could not make an invite code. Try again.", true) end
		local rec = { id = id, name = name, owner = uid, pub = pub, code = code, created = os.time(), members = { [tostring(uid)] = P.player.DisplayName } }
		local okI, newIdx = update("idx", function(idx)
			idx = idx or { list = {} }
			local lower = name:lower()
			for _, e in idx.list do if e.name:lower() == lower then return nil end end
			if #idx.list >= 400 then return nil end
			table.insert(idx.list, { id = id, name = name, pub = pub, n = 1, code = code })
			return idx
		end)
		if not okI then remove("c_" .. code); return fail("Guilds are unavailable right now. Try again soon.", true) end
		if newIdx == nil then remove("c_" .. code); return fail("That name is taken.", true) end
		local okG = update("g_" .. id, function() return rec end)
		if not okG then
			syncIdx({ id = id, gone = true })
			remove("c_" .. code)
			return fail("Could not save the guild. Try again soon.", true)
		end
		apply(P, rec)
		send(P, "toast", "Guild founded: " .. name)
		P.chron("Founded the guild " .. name .. ".")
	end)
end

-- key is a guild id (picked from the public list) or an invite code
function Guilds.join(P: any, rawKey: any)
	if typeof(rawKey) ~= "string" or #rawKey > 20 then return end
	guarded(P, function()
		local S = P.S
		if S.guildId then return send(P, "deny", "Leave your current guild first.") end
		local key = rawKey:upper():gsub("%s", "")
		local gid: string?, viaCode = nil, false
		if #key == CODE_LEN then
			local ok, c = get("c_" .. key)
			if not ok then return send(P, "deny", "Guilds are unavailable right now.") end
			if not c then return send(P, "deny", "No guild has that code.") end
			gid, viaCode = c.id, true
		elseif #key == ID_LEN then
			gid = key
		else
			return send(P, "deny", "Enter a 6 digit invite code.")
		end
		local uid, why = tostring(P.player.UserId), nil
		local ok, rec = update("g_" .. gid, function(old)
			if not old then why = "That guild no longer exists."; return nil end
			if not old.pub and not viaCode then why = "That guild is private. It needs an invite code."; return nil end
			if not old.members[uid] and count(old.members) >= CFG.MAX_MEMBERS then why = "That guild is full."; return nil end
			old.members[uid] = P.player.DisplayName
			return old
		end)
		if not ok then return send(P, "deny", "Guilds are unavailable right now.") end
		if not rec then return send(P, "deny", why or "Could not join that guild.") end
		syncIdx(rec)
		apply(P, rec)
		send(P, "toast", "Joined " .. rec.name)
		P.chron("Joined the guild " .. rec.name .. ".")
	end)
end

function Guilds.leave(P: any)
	guarded(P, function()
		local S = P.S
		local gid = S.guildId
		if not gid then return end
		local uid = P.player.UserId
		local ok, rec = update("g_" .. gid, function(old)
			if not old then return nil end
			old.members[tostring(uid)] = nil
			if next(old.members) == nil then
				old.gone = true
			elseif old.owner == uid then
				local best: number? = nil -- the guild passes to the member with the oldest account id
				for k in old.members do
					local n = tonumber(k)
					if n and (not best or n < best) then best = n end
				end
				old.owner = best
			end
			return old
		end)
		if not ok then return send(P, "deny", "Guilds are unavailable right now.") end
		if rec then
			if rec.gone then remove("g_" .. gid); remove("c_" .. rec.code) end
			syncIdx(rec)
		end
		apply(P, nil)
		send(P, "toast", "You left the guild.")
	end)
end

function Guilds.setPublic(P: any, pub: any)
	if typeof(pub) ~= "boolean" then return end
	guarded(P, function()
		local gid = P.S.guildId
		if not gid then return end
		local uid = P.player.UserId
		local ok, rec = update("g_" .. gid, function(old)
			if not old or old.owner ~= uid then return nil end
			old.pub = pub
			return old
		end)
		if not ok then return send(P, "deny", "Guilds are unavailable right now.") end
		if not rec then return send(P, "deny", "Only the guild's founder can change that.") end
		syncIdx(rec)
		apply(P, rec)
		send(P, "toast", if pub then "Your guild is now public." else "Your guild is now private. New members need the code.")
	end)
end

return Guilds
