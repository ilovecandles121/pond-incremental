--!strict
-- Server entry point: remotes, player lifecycle, simulation tick, saving.
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

-- This is a top-down 2D game: no avatar is ever spawned.
Players.CharacterAutoLoads = false

local Server = script.Parent:WaitForChild("Server")
local Game = require(Server.Game)
local Profile = require(Server.Profile)

local remotes = Instance.new("Folder")
remotes.Name = "Remotes"
local toClient = Instance.new("RemoteEvent")
toClient.Name = "S"
toClient.Parent = remotes
local toServer = Instance.new("RemoteEvent")
toServer.Name = "A"
toServer.Parent = remotes
remotes.Parent = RS

local sessions: { [Player]: any } = {}
local loading: { [Player]: boolean } = {}

local function save(P: any, release: boolean)
	if not P.canSave or P.saving then return end
	P.saving = true
	Profile.save(P.player.UserId, Game.serialize(P.S), release)
	P.saving = false
end

local function onJoin(player: Player)
	loading[player] = true
	local status, data = Profile.load(player.UserId)
	local canSave = true
	if status == "locked" then
		player:Kick("Your pond is still saving on another server. Please rejoin in a moment.")
		return
	elseif status == "error" then
		if RunService:IsStudio() then
			warn("[Pond] DataStore unavailable in Studio (enable API access in Game Settings to test saving). Playing without saving.")
			canSave = false
			data = nil
		else
			player:Kick("Your pond could not be loaded. Please rejoin.")
			return
		end
	end
	if player.Parent ~= Players then return end
	local P = Game.new(player, toClient, data)
	P.canSave = canSave
	P.nextSave = os.clock() + 40 + (player.UserId % 20)
	sessions[player] = P
	loading[player] = nil
end

toServer.OnServerEvent:Connect(function(player: Player, action: any, ...)
	if action == "ready" then
		task.spawn(function()
			local t0 = os.clock()
			while not sessions[player] and player.Parent == Players and os.clock() - t0 < 40 do task.wait(0.2) end
			local P = sessions[player]
			if P then toClient:FireClient(player, "full", Game.snapshot(P)) end
		end)
		return
	end
	local P = sessions[player]
	if P then Game.handle(P, action, ...) end
end)

-- Developer products. Roblox retries until we answer PurchaseGranted, so this must be safe to run twice:
-- every PurchaseId is remembered in the save (flags.receipts) and we only confirm once the grant is saved.
local MarketplaceService = game:GetService("MarketplaceService")
MarketplaceService.ProcessReceipt = function(info)
	local player = Players:GetPlayerByUserId(info.PlayerId)
	if not player then return Enum.ProductPurchaseDecision.NotProcessedYet end
	local P = sessions[player]
	if not P then return Enum.ProductPurchaseDecision.NotProcessedYet end
	local S = P.S
	S.flags.receipts = S.flags.receipts or {}
	local rid = tostring(info.PurchaseId)
	if not S.flags.receipts[rid] then
		local def = Game.productById(info.ProductId)
		if not def then
			warn("[Pond] Unknown developer product id " .. tostring(info.ProductId))
			return Enum.ProductPurchaseDecision.NotProcessedYet
		end
		Game.grantProduct(P, def)
		S.flags.receipts[rid] = os.time()
		local n, oldest, oldestT = 0, nil, math.huge
		for k, t in S.flags.receipts do
			n += 1
			if t < oldestT then oldest, oldestT = k, t end
		end
		if n > 150 and oldest then S.flags.receipts[oldest] = nil end
	end
	if P.canSave and not Profile.save(player.UserId, Game.serialize(S), false) then
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end
	return Enum.ProductPurchaseDecision.PurchaseGranted
end

Players.PlayerAdded:Connect(function(p) task.spawn(onJoin, p) end)
for _, p in Players:GetPlayers() do task.spawn(onJoin, p) end

Players.PlayerRemoving:Connect(function(player: Player)
	local P = sessions[player]
	sessions[player] = nil
	if P then save(P, true) end
end)

RunService.Heartbeat:Connect(function(dt: number)
	dt = math.min(dt, 0.25)
	for _, P in sessions do
		Game.update(P, dt)
		if os.clock() >= P.nextSave then
			P.nextSave = os.clock() + 45
			task.spawn(save, P, false)
		end
	end
end)

game:BindToClose(function()
	local pending = 0
	for player, P in sessions do
		pending += 1
		task.spawn(function()
			save(P, true)
			pending -= 1
		end)
	end
	if RunService:IsStudio() then return end
	local t0 = os.clock()
	while pending > 0 and os.clock() - t0 < 25 do task.wait(0.2) end
end)
