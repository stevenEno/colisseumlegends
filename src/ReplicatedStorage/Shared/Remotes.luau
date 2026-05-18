--!strict
-- RemoteEvent / RemoteFunction registry. Creates a single folder under
-- ReplicatedStorage.Remotes the first time it's required on the server,
-- and waits for it on the client.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Remotes = {}

local FOLDER_NAME = "Remotes"

-- Stable list of channel names. Add new ones here.
local EVENT_NAMES = {
	-- Lobby / matchmaking
	"JoinQueue", "LeaveQueue", "QueueUpdate", "MatchStart", "MatchEnd",
	"LeaveMatch",
	-- Loadout
	"SetLoadout", "LoadoutSynced",
	-- Combat
	"AttackRequest", "AttackResult", "BlockState", "ParryResult",
	"DamageApplied", "HealthUpdate", "KillFeed", "SprintState", "DodgeRequest", "DodgeResult",
	-- Career
	"CareerProgress", "CareerObjective", "CareerComplete",
	-- Monsters
	"MonsterSpawned", "MonsterDespawned", "MonsterHealth",
	-- Economy
	"PurchaseItem", "PurchaseResult", "PromptDevProduct", "PromptGamePass",
	"CurrencyUpdate", "InventoryUpdate", "DailyRewardClaim", "DailyRewardResult",
	-- Tutorial
	"TutorialComplete",
	-- First-time starter weapon choice
	"ChooseStarter", "StarterChosen",
	-- Misc
	"Notification", "CameraShake",
}

local FUNCTION_NAMES = {
	"GetProfile",   -- returns the player's profile snapshot
	"GetCatalog",   -- weapons + armor data (sent once at join)
	"GetLeaderboard",
}

local function ensureFolder(): Folder
	local folder = ReplicatedStorage:FindFirstChild(FOLDER_NAME)
	if folder then
		return folder :: Folder
	end
	if RunService:IsServer() then
		folder = Instance.new("Folder")
		folder.Name = FOLDER_NAME
		folder.Parent = ReplicatedStorage
		for _, n in EVENT_NAMES do
			local re = Instance.new("RemoteEvent")
			re.Name = n
			re.Parent = folder
		end
		for _, n in FUNCTION_NAMES do
			local rf = Instance.new("RemoteFunction")
			rf.Name = n
			rf.Parent = folder
		end
		return folder :: Folder
	else
		return ReplicatedStorage:WaitForChild(FOLDER_NAME) :: Folder
	end
end

function Remotes.event(name: string): RemoteEvent
	local folder = ensureFolder()
	local re = folder:FindFirstChild(name)
	assert(re and re:IsA("RemoteEvent"), `RemoteEvent "{name}" not found`)
	return re :: RemoteEvent
end

function Remotes.func(name: string): RemoteFunction
	local folder = ensureFolder()
	local rf = folder:FindFirstChild(name)
	assert(rf and rf:IsA("RemoteFunction"), `RemoteFunction "{name}" not found`)
	return rf :: RemoteFunction
end

return Remotes
