--!strict
-- Client bootstrap. Loads all UI sub-modules under StarterPlayerScripts.UI
-- and the combat input controller.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")

local localPlayer = Players.LocalPlayer
local scripts = localPlayer:WaitForChild("PlayerScripts")

-- Shared must be replicated by Rojo. WaitForChild guards against load race.
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Remotes = require(Shared.Remotes)

-- Fetch one-shot data: profile + full catalog.
local function safeInvoke(rf: RemoteFunction)
	local ok, res = pcall(function() return rf:InvokeServer() end)
	if not ok then return nil end
	return res
end

local profile  = safeInvoke(Remotes.func("GetProfile"))
local catalog  = safeInvoke(Remotes.func("GetCatalog"))

-- A global table other UI modules can read. We deliberately keep it small
-- and read-mostly; mutations go through the server.
_G.ColosseumClient = {
	profile = profile,
	catalog = catalog,
	currentMode = nil,
}

-- Wire push channels to mutate the cache.
Remotes.event("CurrencyUpdate").OnClientEvent:Connect(function(payload)
	if not _G.ColosseumClient.profile then return end
	_G.ColosseumClient.profile.denarii = payload.denarii
	_G.ColosseumClient.profile.aurei = payload.aurei
end)
Remotes.event("InventoryUpdate").OnClientEvent:Connect(function(payload)
	if not _G.ColosseumClient.profile then return end
	for k, v in payload do
		_G.ColosseumClient.profile[k] = v
	end
end)
Remotes.event("CareerProgress").OnClientEvent:Connect(function(payload)
	if not _G.ColosseumClient.profile then return end
	_G.ColosseumClient.profile.rank = payload.rank
	_G.ColosseumClient.profile.xp = payload.xp
	_G.ColosseumClient.profile.xpToNext = payload.xpToNext
end)

-- UI files end in `.client.luau`, which Rojo syncs as LocalScripts. They run
-- on their own as siblings of this script — no require needed.

print("[Colosseum Legends] Client ready")
