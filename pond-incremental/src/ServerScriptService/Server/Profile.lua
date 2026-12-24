--!strict
-- Persistence: UpdateAsync with retry/backoff and a soft session lock so two servers never own one save.
local DataStoreService = game:GetService("DataStoreService")
local RunService = game:GetService("RunService")
local RS = game:GetService("ReplicatedStorage")
local Config = require(RS.Shared.Config)

local Profile = {}
local VERSION = 1
local LOCK_STALE = 150

local store = DataStoreService:GetDataStore(Config.DATASTORE)

local function retry(attempts: number, fn: () -> any): (boolean, any)
	local delay = 1
	local lastErr: any = nil
	for i = 1, attempts do
		local ok, res = pcall(fn)
		if ok then return true, res end
		lastErr = res
		if tostring(res):find("StudioAccessToApisNotAllowed", 1, true) then return false, res end
		if i < attempts then task.wait(delay); delay = math.min(delay * 2, 8) end
	end
	return false, lastErr
end

local function keyFor(userId: number): string
	return "u_" .. userId
end

-- Returns status: "ok" (data may be nil for a new player), "locked", or "error"
function Profile.load(userId: number): (string, any?)
	local key = keyFor(userId)
	for attempt = 1, 4 do
		local locked = false
		local found: any = nil
		local ok, err = retry(4, function()
			locked = false
			found = nil
			return store:UpdateAsync(key, function(old: any)
				locked = false
				if old and old.lock and old.lock.job ~= game.JobId and os.time() - old.lock.t < LOCK_STALE then
					locked = true
					return nil
				end
				local rec = old or { version = VERSION }
				found = rec.data
				rec.lock = { job = game.JobId, t = os.time() }
				return rec
			end)
		end)
		if not ok then return "error", err end
		if not locked then return "ok", found end
		task.wait(3)
	end
	return "locked", nil
end

function Profile.save(userId: number, data: any, release: boolean): boolean
	local key = keyFor(userId)
	local ok = retry(4, function()
		return store:UpdateAsync(key, function(old: any)
			if old and old.lock and old.lock.job ~= game.JobId and os.time() - old.lock.t < LOCK_STALE then
				return nil -- someone else owns it now; do not overwrite
			end
			return {
				version = VERSION,
				data = data,
				lock = if release then nil else { job = game.JobId, t = os.time() },
			}
		end)
	end)
	return ok
end

Profile.isStudio = RunService:IsStudio()

return Profile
